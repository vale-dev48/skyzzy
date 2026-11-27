#include "canvasitem.h"

#include <QtTest>

// Guida il canvas con veri eventi mouse e controlla i pixel salvati su file.
class TestCanvas : public QObject
{
    Q_OBJECT

    QTemporaryDir m_dir;

    static void send(CanvasItem &c, QEvent::Type type, QPointF p, Qt::MouseButton button)
    {
        const Qt::MouseButtons held = type == QEvent::MouseButtonRelease ? Qt::NoButton : button;
        QMouseEvent event(type, p, p, button, held, Qt::NoModifier);
        QCoreApplication::sendEvent(&c, &event);
    }

    static void drag(CanvasItem &c, QPointF from, QPointF to,
                     Qt::MouseButton button = Qt::LeftButton)
    {
        send(c, QEvent::MouseButtonPress, from, button);
        send(c, QEvent::MouseMove, to, button);
        send(c, QEvent::MouseButtonRelease, to, button);
    }

    QImage snapshot(CanvasItem &c)
    {
        const QString path = m_dir.filePath("shot.png");
        if (!c.save(QUrl::fromLocalFile(path)))
            return {};
        return QImage(path);
    }

    static void setup(CanvasItem &c)
    {
        c.newImage(100, 80);
        c.setSize({100, 80});
        c.setProperty("primaryColor", QColor(Qt::red));
        c.setProperty("strokeSize", 4);
    }

private slots:
    void brushStrokeUndoRedo()
    {
        CanvasItem c;
        setup(c);
        drag(c, {10, 40}, {90, 40});
        QCOMPARE(snapshot(c).pixelColor(50, 40), QColor(Qt::red));
        c.undo();
        QCOMPARE(snapshot(c).pixelColor(50, 40), QColor(Qt::white));
        c.redo();
        QCOMPARE(snapshot(c).pixelColor(50, 40), QColor(Qt::red));
    }

    void shapeAndFill()
    {
        CanvasItem c;
        setup(c);
        c.setTool("shape");
        drag(c, {20, 20}, {70, 60});
        c.setTool("fill");
        c.setProperty("primaryColor", QColor(Qt::blue));
        drag(c, {45, 40}, {45, 40});
        const QImage image = snapshot(c);
        QCOMPARE(image.pixelColor(45, 40), QColor(Qt::blue));
        QCOMPARE(image.pixelColor(20, 40), QColor(Qt::red));
        QCOMPARE(image.pixelColor(5, 5), QColor(Qt::white));
    }

    void moveSelectionAndUndo()
    {
        CanvasItem c;
        setup(c);
        drag(c, {10, 10}, {20, 10});
        c.setTool("select");
        drag(c, {5, 5}, {30, 20});
        QCOMPARE(c.selectionRect(), QRect(5, 5, 25, 15));
        drag(c, {10, 10}, {60, 50});
        c.deselect();
        QImage image = snapshot(c);
        QCOMPARE(image.pixelColor(65, 50), QColor(Qt::red));
        QCOMPARE(image.pixelColor(15, 10), QColor(Qt::white));
        c.undo();
        QCOMPARE(snapshot(c).pixelColor(15, 10), QColor(Qt::red));
        c.redo();
        QCOMPARE(snapshot(c).pixelColor(65, 50), QColor(Qt::red));
    }

    void cropRotateScaleAndText()
    {
        CanvasItem c;
        setup(c);
        c.setTool("select");
        drag(c, {0, 0}, {40, 30});
        c.crop();
        QCOMPARE(c.imageSize(), QSize(40, 30));
        c.rotate(90);
        QCOMPARE(c.imageSize(), QSize(30, 40));
        c.scaleImage(60, 80);
        QCOMPARE(c.imageSize(), QSize(60, 80));
        QFont font;
        font.setPixelSize(30);
        c.commitText(2, 2, 56, "MM", font);
        const QImage image = snapshot(c);
        bool inked = false;
        for (int y = 0; y < image.height(); ++y)
            for (int x = 0; x < image.width(); ++x)
                inked |= image.pixelColor(x, y) != QColor(Qt::white);
        QVERIFY(inked);
        QVERIFY(!c.modified());
    }

    void reloadsSavedFile()
    {
        CanvasItem c;
        setup(c);
        drag(c, {10, 40}, {90, 40});
        QVERIFY(c.save(QUrl::fromLocalFile(m_dir.filePath("senza-estensione"))));
        CanvasItem other;
        QVERIFY(other.load(QUrl::fromLocalFile(m_dir.filePath("senza-estensione.png"))));
        QCOMPARE(other.imageSize(), QSize(100, 80));
        QCOMPARE(snapshot(other).pixelColor(50, 40), QColor(Qt::red));
    }
};

QTEST_MAIN(TestCanvas)
#include "test_canvas.moc"
