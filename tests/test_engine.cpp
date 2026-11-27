#include "paintengine.h"

#include <QtTest>

using namespace PaintEngine;

static QImage white(int w = 40, int h = 40)
{
    QImage image(w, h, QImage::Format_ARGB32_Premultiplied);
    image.fill(Qt::white);
    return image;
}

class TestEngine : public QObject
{
    Q_OBJECT

private slots:
    void fillCoversWholeBlankImage()
    {
        QImage image = white();
        QCOMPARE(floodFill(image, {5, 5}, Qt::red), image.rect());
        QCOMPARE(image.pixelColor(0, 0), QColor(Qt::red));
        QCOMPARE(image.pixelColor(39, 39), QColor(Qt::red));
    }

    void fillStopsAtBorder()
    {
        QImage image = white();
        {
            QPainter painter(&image);
            painter.fillRect(20, 0, 1, 40, Qt::black);
        }
        floodFill(image, {0, 0}, Qt::blue);
        QCOMPARE(image.pixelColor(19, 39), QColor(Qt::blue));
        QCOMPARE(image.pixelColor(20, 10), QColor(Qt::black));
        QCOMPARE(image.pixelColor(21, 10), QColor(Qt::white));
    }

    void fillOutsideOrSameColorDoesNothing()
    {
        QImage image = white();
        QVERIFY(floodFill(image, {-1, 0}, Qt::red).isEmpty());
        QVERIFY(floodFill(image, {1, 1}, Qt::white).isEmpty());
    }

    void everyShapeStaysInItsRectangle()
    {
        const QRectF bounds(10, 10, 100, 60);
        for (const char *name : {"line", "rect", "roundrect", "ellipse", "triangle",
                                 "righttriangle", "diamond", "pentagon", "hexagon", "arrow",
                                 "star", "heart"}) {
            const QPainterPath path = shapePath(name, bounds.topLeft(), bounds.bottomRight());
            QVERIFY2(!path.isEmpty(), name);
            QVERIFY2(bounds.adjusted(-1, -1, 1, 1).contains(path.boundingRect()), name);
        }
    }

    void shiftConstrains()
    {
        QCOMPARE(constrain("rect", {0, 0}, {30, 10}), QPointF(30, 30));
        const QPointF line = constrain("line", {0, 0}, {30, 2});
        QVERIFY(qAbs(line.y()) < 0.001);
    }

    void pencilDrawsHardPixels()
    {
        QImage layer = white();
        layer.fill(Qt::transparent);
        strokeSegment(layer, "pencil", {2, 2}, {30, 2}, Qt::black, 1);
        QCOMPARE(layer.pixelColor(15, 2), QColor(Qt::black));
        QCOMPARE(layer.pixelColor(15, 4).alpha(), 0);
    }

    void translucentBrushes()
    {
        QVERIFY(brushOpacity("highlighter") < brushOpacity("marker"));
        QCOMPARE(brushOpacity("round"), 1.0);
    }
};

QTEST_GUILESS_MAIN(TestEngine)
#include "test_engine.moc"
