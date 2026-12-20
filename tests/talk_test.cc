// Talks through AudioTalker, with a test tone for the microphone, to a local RTSP server, and breaks things on the way.
// The server is MediaMTX when ./mediamtx is there, else the command in TALK_TEST_SERVER, which records each session
// into talk.ogg.
#include <cstdio>
#include <cstdlib>
#include <functional>

#include <QtCore/QCoreApplication>
#include <QtCore/QElapsedTimer>
#include <QtCore/QFile>
#include <QtCore/QProcess>
#include <QtCore/QThreadPool>

#include "AudioTalker.h"

namespace {

using State = AudioTalker::State;
QProcess server;
const bool mediamtx = QFile::exists(QStringLiteral("./mediamtx"));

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

void pause(int ms)
{
    waitFor([] { return false; }, ms);
}

void startServer()
{
    server.setProcessChannelMode(QProcess::ForwardedChannels);
    if (mediamtx) {
        server.start(QStringLiteral("./mediamtx"), {QStringLiteral("mediamtx.yml")});
    } else {
        QStringList command = qEnvironmentVariable("TALK_TEST_SERVER").split(QLatin1Char(' '), Qt::SkipEmptyParts);
        check(!command.isEmpty(), "./mediamtx or TALK_TEST_SERVER");
        server.start(command.takeFirst(), command);
    }
    check(server.waitForStarted(), "server started");
    pause(1500);
}

QString run(const QString& program, const QStringList& arguments)
{
    QProcess process;
    process.start(program, arguments);
    waitFor([&] { return process.state() == QProcess::NotRunning; }, 20000);
    return QString::fromUtf8(process.readAllStandardOutput()).simplified();
}

/// The codec and sample rate the server has, as ffprobe tells them.
QString probeServer()
{
    const QString out = run(QStringLiteral("ffprobe"), {"-v", "error", "-rtsp_transport", "tcp", "-show_entries", "stream=codec_name,sample_rate", "-of", "csv=p=0",
                                                         "rtsp://127.0.0.1:8554/talk"});
    std::printf("ffprobe: %s\n", qPrintable(out));
    return out;
}

}  // namespace

int main(int argc, char** argv)
{
    QCoreApplication app(argc, argv);
    gst_init(&argc, &argv);
    const QString url = QStringLiteral("rtsp://127.0.0.1:8554/talk");
    std::printf("server: %s\n", mediamtx ? "mediamtx" : "TALK_TEST_SERVER");

    check(AudioTalker::isValidUrl(url) && AudioTalker::isValidUrl("rtsp://100.64.1.2:8556/talk") && !AudioTalker::isValidUrl("rtsp://host")
              && !AudioTalker::isValidUrl("rtmp://host/talk") && !AudioTalker::isValidUrl("talk"),
          "URL validation");

    {
        AudioTalker talker(nullptr, QByteArrayLiteral("audiotestsrc is-live=true wave=sine volume=0.3"));
        bool everLive = false;
        double loudest = 0;
        QObject::connect(&talker, &AudioTalker::stateChanged, [&] {
            everLive = everLive || (talker.state() == State::Live);
            std::printf("  state %d %s\n", static_cast<int>(talker.state()), qPrintable(talker.errorText()));
        });
        QObject::connect(&talker, &AudioTalker::levelChanged, [&] { loudest = std::max(loudest, talker.level()); });

        talker.start(QStringLiteral("rtsp://host"));
        check((talker.state() == State::Failed) && !talker.errorText().isEmpty(), "turns down an address without a path");

        talker.start(url);
        check(talker.state() == State::Connecting, "connects");
        check(waitFor([&] { return talker.state() == State::Failed; }, 10000) && !everLive, "reports a speaker that isn't there, never live");

        startServer();
        talker.start(url);
        check(waitFor([&] { return talker.state() == State::Live; }, 8000), "live once the server is there");
        pause(2500);
        check((loudest > 0.3) && (loudest < 1.0), "measures the microphone's loudness");
        if (mediamtx) {
            const QString streams = probeServer();
            check(streams.contains("opus") && streams.contains("48000"), "server has Opus at 48 kHz");
        }

        talker.stop();
        check((talker.state() == State::Off) && (talker.level() == 0), "stops at once");
        if (mediamtx) {
            pause(1500);
            check(probeServer().isEmpty(), "server's stream ended");
        } else {
            pause(1500);
            const QString recorded = run(QStringLiteral("ffprobe"), {"-v", "error", "-show_entries", "stream=codec_name,sample_rate:format=duration", "-of", "csv=p=0", "talk.ogg"});
            std::printf("recorded: %s\n", qPrintable(recorded));
            check(recorded.contains("opus") && recorded.contains("48000"), "server got Opus at 48 kHz");
            check(recorded.section(QLatin1Char(' '), -1).toDouble() > 2.0, "server got the whole talk, to its end");
        }

        talker.start(url);
        check(waitFor([&] { return talker.state() == State::Live; }, 8000), "live again");
        server.kill();
        server.waitForFinished();
        check(waitFor([&] { return talker.state() == State::Failed; }, 15000) && (talker.level() == 0), "notices the server is lost");
        check(QThreadPool::globalInstance()->waitForDone(6000), "lets the lost session go");

        startServer();
        talker.start(url);
        check(waitFor([&] { return talker.state() == State::Live; }, 8000), "live before shutdown");
        talker.shutDown();
    }
    {
        AudioTalker broken(nullptr, QByteArrayLiteral("nosuchsource"));
        broken.start(url);
        check(broken.state() == State::Failed, "tells of a missing component");
    }
    server.kill();
    server.waitForFinished();
    std::printf("ALL PASSED\n");
    return 0;
}
