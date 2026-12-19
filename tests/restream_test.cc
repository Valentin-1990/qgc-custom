// Streams a test camera to a local RTMP server through StreamTap and RtmpRestreamer, and breaks things on the way.
#include <atomic>
#include <cstdio>
#include <cstdlib>
#include <functional>

#include <QtCore/QCoreApplication>
#include <QtCore/QElapsedTimer>
#include <QtCore/QProcess>

#include "RtmpRestreamer.h"

namespace {

using State = RtmpRestreamer::State;
std::atomic<quint64> frames = 0;
QProcess server;

void check(bool ok, const char* what)
{
    std::printf("%s: %s\n", ok ? "PASS" : "FAIL", what);
    std::fflush(stdout);
    if (!ok) {
        server.kill();
        server.waitForFinished();
        std::_Exit(1);
    }
}

bool waitFor(const std::function<bool()>& condition, int ms)
{
    QElapsedTimer timer;
    timer.start();
    while (!condition()) {
        if (timer.elapsed() > ms) {
            return false;
        }
        QCoreApplication::processEvents(QEventLoop::AllEvents, 20);
        g_usleep(5000);
    }
    return true;
}

GstElement* camera(const std::shared_ptr<StreamTap>& tap, const char* encoder, int size = 320, const char* payloader = "rtppcmapay")
{
    const QByteArray text = QStringLiteral("videotestsrc is-live=true ! video/x-raw,width=%1,height=240,framerate=25/1 ! %2 "
                                           "! identity name=v ! fakesink sync=false async=false "
                                           "audiotestsrc is-live=true samplesperbuffer=160 ! audio/x-raw,rate=8000,channels=1 ! alawenc ! %3 "
                                           "! identity name=a ! fakesink name=heard signal-handoffs=true sync=false async=false")
                                .arg(size).arg(QLatin1String(encoder), QLatin1String(payloader)).toUtf8();
    GstElement* const pipeline = gst_parse_launch(text.constData(), nullptr);
    check(pipeline != nullptr, "camera pipeline");
    for (const char* const name : {"v", "a"}) {
        GstElement* const element = gst_bin_get_by_name(GST_BIN(pipeline), name);
        GstPad* const pad = gst_element_get_static_pad(element, "src");
        if (*name == 'v') {
            gst_pad_add_probe(pad, GST_PAD_PROBE_TYPE_BUFFER, [](GstPad*, GstPadProbeInfo*, gpointer) { ++frames; return GST_PAD_PROBE_OK; }, nullptr, nullptr);
        }
        StreamTap::attach(tap, pad, (*name == 'v') ? StreamTap::Media::Video : StreamTap::Media::Audio);
        if (*name == 'a') {
            StreamTap::attachMute(tap, pad);
        }
        gst_object_unref(pad);
        gst_object_unref(element);
    }
    gst_element_set_state(pipeline, GST_STATE_PLAYING);
    return pipeline;
}

void stopCamera(GstElement* pipeline)
{
    gst_element_set_state(pipeline, GST_STATE_NULL);
    gst_object_unref(pipeline);
}

void startServer()
{
    server.setProcessChannelMode(QProcess::ForwardedChannels);
    server.start(QStringLiteral("./mediamtx"), {QStringLiteral("mediamtx.yml")});
    check(server.waitForStarted(), "server started");
    waitFor([] { return false; }, 1500);
}

QString probe()
{
    QString out;
    for (int attempt = 0; (attempt < 5) && out.isEmpty(); ++attempt) {
        QProcess ffprobe;
        ffprobe.start(QStringLiteral("ffprobe"),
                      {"-v", "error", "-rtsp_transport", "tcp", "-show_entries", "stream=codec_name,width", "-of", "csv=p=0", "rtsp://127.0.0.1:8554/live/test"});
        waitFor([&] { return ffprobe.state() == QProcess::NotRunning; }, 20000);
        out = QString::fromUtf8(ffprobe.readAllStandardOutput()).simplified();
        waitFor([] { return false; }, 500);
    }
    std::printf("ffprobe: %s\n", qPrintable(out));
    return out;
}

constexpr const char* kH264 = "x264enc tune=zerolatency key-int-max=25 bitrate=300 ! h264parse config-interval=-1 ! video/x-h264,stream-format=byte-stream,alignment=au";
constexpr const char* kH265 = "x265enc tune=zerolatency key-int-max=25 ! h265parse config-interval=-1 ! video/x-h265,stream-format=byte-stream,alignment=au";

}  // namespace

int main(int argc, char** argv)
{
    QCoreApplication app(argc, argv);
    gst_init(&argc, &argv);
    const QString url = QStringLiteral("rtmp://127.0.0.1:1935/live/test");

    check(RtmpRestreamer::isValidUrl("rtmps://host/app/key?x=1") && !RtmpRestreamer::isValidUrl("rtsp://host/a") && !RtmpRestreamer::isValidUrl("rtmp://host"), "URL validation");

    auto tap = std::make_shared<StreamTap>();
    {
        RtmpRestreamer out;
        QObject::connect(&out, &RtmpRestreamer::stateChanged, [&] { std::printf("  state %d %s\n", static_cast<int>(out.state()), qPrintable(out.errorText())); });

        out.start(tap, url, true);
        check(waitFor([&] { return out.state() == State::WaitingForVideo; }, 1000), "waits for a camera that sends nothing");

        GstElement* source = camera(tap, kH264);
        check(waitFor([&] { return out.state() == State::Reconnecting; }, 8000), "reports a server that isn't there");
        const quint64 before = frames;
        waitFor([] { return false; }, 2000);
        check((frames - before) > 35, "camera keeps its frame rate without a server");

        startServer();
        check(waitFor([&] { return out.state() == State::Live; }, 20000), "live once the server is there");
        QString streams = probe();
        check(streams.contains("h264") && streams.contains("aac"), "server has H.264 and AAC");

        server.kill();
        server.waitForFinished();
        check(waitFor([&] { return out.state() == State::Reconnecting; }, 15000), "notices the server is lost");
        startServer();
        check(waitFor([&] { return out.state() == State::Live; }, 40000), "live again by itself");

        stopCamera(source);
        check(waitFor([&] { return out.state() == State::WaitingForVideo; }, 6000), "notices the camera is lost");
        source = camera(tap, kH264);
        check(waitFor([&] { return out.state() == State::Live; }, 10000), "goes on with a camera that reconnected");
        check(probe().contains("h264"), "server has video after the camera reconnected");

        stopCamera(source);
        source = camera(tap, kH264, 640);
        check(waitFor([&] { return out.state() == State::Reconnecting; }, 8000) && waitFor([&] { return out.state() == State::Live; }, 20000), "follows a new picture size");
        check(probe().contains("640"), "server has the new size");

        out.start(tap, url, false);
        check(waitFor([&] { return out.state() == State::Live; }, 20000), "restarts without sound");
        streams = probe();
        check(streams.contains("h264") && !streams.contains("aac"), "sends no sound unless asked to");

        out.stop();
        check(out.state() == State::Off, "stops");
        const quint64 after = frames;
        waitFor([] { return false; }, 1000);
        check((frames - after) > 15, "camera goes on after the stream stopped");

        // TLS works, and a certificate nobody vouches for is turned down.
        out.start(tap, QStringLiteral("rtmps://127.0.0.1:1936/live/test"), false);
        check(waitFor([&] { return out.state() == State::Reconnecting; }, 15000), "turns down a server with an untrusted certificate");
        out.stop();
        stopCamera(source);

        source = camera(tap, kH265);
        out.start(tap, url, false);
        check(waitFor([&] { return out.state() == State::Failed; }, 10000), "tells that H.265 can't be streamed");
        out.stop();

        // The mute keeps the sound from the player.
        GstElement* const heard = gst_bin_get_by_name(GST_BIN(source), "heard");
        static std::atomic<int> packets = 0;
        g_signal_connect(heard, "handoff", G_CALLBACK(+[](GstElement*, GstBuffer*, GstPad*, gpointer) { ++packets; }), nullptr);
        waitFor([] { return false; }, 500);
        check(packets == 0, "muted from the start");
        tap->setMuted(false);
        waitFor([] { return false; }, 500);
        check(packets > 5, "heard once unmuted");
        gst_object_unref(heard);

        stopCamera(source);
        source = camera(tap, kH264, 320, "rtppcmapay ! capssetter replace=true caps=\"application/x-rtp,media=audio,clock-rate=8000,encoding-name=NOSUCHCODEC,payload=99\"");
        out.start(tap, url, true);
        check(waitFor([&] { return out.state() == State::Live; }, 20000) && !out.errorText().isEmpty(), "goes without sound that can't be decoded, and says so");
        check(probe().contains("h264"), "server has that stream");
        out.stop();
        stopCamera(source);
        source = camera(tap, kH264);
        out.start(tap, url, false);
        check(waitFor([&] { return out.state() == State::Live; }, 20000), "live before shutdown");
        out.shutDown();
        stopCamera(source);
    }
    server.terminate();
    server.waitForFinished();
    std::printf("ALL PASSED\n");
    return 0;
}
