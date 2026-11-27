#include "canvasitem.h"

#include <QCommandLineParser>
#include <QFileInfo>
#include <QGuiApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QTimer>

#ifdef Q_OS_WIN
#include <windows.h>
#include <dwmapi.h>
#endif

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);
    QCoreApplication::setApplicationName(QStringLiteral("Skyzzy"));
    QGuiApplication::setWindowIcon(QIcon(QStringLiteral(":/assets/logo.png")));
    QQuickStyle::setStyle(QStringLiteral("Basic"));

    QCommandLineParser parser;
    parser.addHelpOption();
    parser.addPositionalArgument(QStringLiteral("file"), QStringLiteral("Immagine da aprire"));
    // Opzioni di sviluppo per verificare l'interfaccia.
    QCommandLineOption screenshot(QStringLiteral("screenshot"),
                                  QStringLiteral("Salva la finestra in <png> ed esce."),
                                  QStringLiteral("png"));
    QCommandLineOption demo(QStringLiteral("demo"), QStringLiteral("Disegno di esempio."));
    QCommandLineOption tool(QStringLiteral("tool"), QStringLiteral("Strumento iniziale."),
                            QStringLiteral("nome"));
    parser.addOptions({screenshot, demo, tool});
    parser.process(app);

    QQmlApplicationEngine engine;
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app,
                     [] { QCoreApplication::exit(1); }, Qt::QueuedConnection);
    engine.loadFromModule("Skyzzy", "Main");
    if (engine.rootObjects().isEmpty())
        return 1;

    auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().constFirst());
    auto *canvas = window->findChild<CanvasItem *>(QStringLiteral("canvas"));

#ifdef Q_OS_WIN
    // Angoli arrotondati di Windows 11 anche per la finestra senza cornice.
    const DWORD round = 2; // DWMWCP_ROUND
    DwmSetWindowAttribute(reinterpret_cast<HWND>(window->winId()), 33, &round, sizeof(round));
#endif

    if (canvas) {
        if (!parser.positionalArguments().isEmpty()) {
            const QFileInfo file(parser.positionalArguments().constFirst());
            canvas->load(QUrl::fromLocalFile(file.absoluteFilePath()));
        }
        if (parser.isSet(demo))
            canvas->drawDemo();
        if (parser.isSet(tool))
            canvas->setTool(parser.value(tool));
    }

    if (parser.isSet(screenshot)) {
        QTimer::singleShot(1500, window, [window, path = parser.value(screenshot)] {
            const bool ok = window->grabWindow().save(path);
            QCoreApplication::exit(ok ? 0 : 1);
        });
    }
    return app.exec();
}
