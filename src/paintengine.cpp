#include "paintengine.h"

#include <QRandomGenerator>
#include <QtMath>
#include <vector>

namespace PaintEngine {

QRect floodFill(QImage &image, QPoint start, const QColor &color)
{
    if (!image.rect().contains(start))
        return {};
    Q_ASSERT(image.depth() == 32);

    // Colore convertito nel formato nativo dell'immagine.
    QImage probe(1, 1, image.format());
    probe.fill(color);
    const QRgb replacement = *reinterpret_cast<const QRgb *>(probe.constScanLine(0));
    const QRgb target = reinterpret_cast<const QRgb *>(image.constScanLine(start.y()))[start.x()];
    if (target == replacement)
        return {};

    const int w = image.width();
    const int h = image.height();
    auto line = [&image](int y) { return reinterpret_cast<QRgb *>(image.scanLine(y)); };

    int minX = start.x(), maxX = start.x(), minY = start.y(), maxY = start.y();
    std::vector<QPoint> stack{start};

    // Scanline fill: una riga intera per volta. I pixel già scritti non sono più "target".
    while (!stack.empty()) {
        const QPoint p = stack.back();
        stack.pop_back();
        const int y = p.y();
        QRgb *row = line(y);
        if (row[p.x()] != target)
            continue;
        int left = p.x();
        while (left > 0 && row[left - 1] == target)
            --left;
        int right = p.x();
        while (right < w - 1 && row[right + 1] == target)
            ++right;
        std::fill(row + left, row + right + 1, replacement);

        minX = qMin(minX, left);
        maxX = qMax(maxX, right);
        minY = qMin(minY, y);
        maxY = qMax(maxY, y);

        for (int ny : {y - 1, y + 1}) {
            if (ny < 0 || ny >= h)
                continue;
            const QRgb *other = line(ny);
            bool inRun = false;
            for (int x = left; x <= right; ++x) {
                const bool match = other[x] == target;
                if (match && !inRun)
                    stack.push_back({x, ny});
                inRun = match;
            }
        }
    }
    return QRect(QPoint(minX, minY), QPoint(maxX, maxY));
}

static QPainterPath polygonIn(const QRectF &r, const QList<QPointF> &unit)
{
    QPainterPath path;
    for (int i = 0; i < unit.size(); ++i) {
        const QPointF p(r.x() + unit[i].x() * r.width(), r.y() + unit[i].y() * r.height());
        i == 0 ? path.moveTo(p) : path.lineTo(p);
    }
    path.closeSubpath();
    return path;
}

// Poligono regolare o stella, normalizzato per riempire il quadrato unitario.
static QList<QPointF> radial(int points, qreal innerRatio)
{
    QList<QPointF> out;
    const int n = innerRatio > 0 ? points * 2 : points;
    for (int i = 0; i < n; ++i) {
        const qreal radius = (innerRatio > 0 && i % 2) ? innerRatio : 1.0;
        const qreal angle = -M_PI_2 + i * 2 * M_PI / n;
        out << QPointF(radius * qCos(angle), radius * qSin(angle));
    }
    qreal minX = 1, maxX = -1, minY = 1, maxY = -1;
    for (const QPointF &p : std::as_const(out)) {
        minX = qMin(minX, p.x());
        maxX = qMax(maxX, p.x());
        minY = qMin(minY, p.y());
        maxY = qMax(maxY, p.y());
    }
    for (QPointF &p : out)
        p = QPointF((p.x() - minX) / (maxX - minX), (p.y() - minY) / (maxY - minY));
    return out;
}

QPainterPath shapePath(const QString &shape, QPointF from, QPointF to)
{
    const QRectF r = QRectF(from, to).normalized();
    QPainterPath path;

    if (shape == u"line") {
        path.moveTo(from);
        path.lineTo(to);
    } else if (shape == u"rect") {
        path.addRect(r);
    } else if (shape == u"roundrect") {
        const qreal radius = qMin(r.width(), r.height()) * 0.2;
        path.addRoundedRect(r, radius, radius);
    } else if (shape == u"ellipse") {
        path.addEllipse(r);
    } else if (shape == u"triangle") {
        path = polygonIn(r, {{0.5, 0}, {1, 1}, {0, 1}});
    } else if (shape == u"righttriangle") {
        path = polygonIn(r, {{0, 0}, {1, 1}, {0, 1}});
    } else if (shape == u"diamond") {
        path = polygonIn(r, {{0.5, 0}, {1, 0.5}, {0.5, 1}, {0, 0.5}});
    } else if (shape == u"pentagon") {
        path = polygonIn(r, radial(5, 0));
    } else if (shape == u"hexagon") {
        path = polygonIn(r, {{0.25, 0}, {0.75, 0}, {1, 0.5}, {0.75, 1}, {0.25, 1}, {0, 0.5}});
    } else if (shape == u"arrow") {
        path = polygonIn(r, {{0, 0.3}, {0.55, 0.3}, {0.55, 0}, {1, 0.5},
                             {0.55, 1}, {0.55, 0.7}, {0, 0.7}});
    } else if (shape == u"star") {
        path = polygonIn(r, radial(5, 0.42));
    } else if (shape == u"heart") {
        auto at = [&r](qreal x, qreal y) {
            return QPointF(r.x() + x * r.width(), r.y() + y * r.height());
        };
        path.moveTo(at(0.5, 1));
        path.cubicTo(at(0.15, 0.72), at(0, 0.52), at(0, 0.29));
        path.cubicTo(at(0, -0.06), at(0.4, -0.08), at(0.5, 0.22));
        path.cubicTo(at(0.6, -0.08), at(1, -0.06), at(1, 0.29));
        path.cubicTo(at(1, 0.52), at(0.85, 0.72), at(0.5, 1));
        path.closeSubpath();
    }
    return path;
}

QPointF constrain(const QString &shape, QPointF from, QPointF to)
{
    const qreal dx = to.x() - from.x();
    const qreal dy = to.y() - from.y();
    if (shape == u"line") {
        const qreal length = std::hypot(dx, dy);
        const qreal angle = std::round(std::atan2(dy, dx) / M_PI_4) * M_PI_4;
        return from + QPointF(length * qCos(angle), length * qSin(angle));
    }
    const qreal side = qMax(qAbs(dx), qAbs(dy));
    return from + QPointF(dx < 0 ? -side : side, dy < 0 ? -side : side);
}

qreal brushOpacity(const QString &brush)
{
    if (brush == u"marker")
        return 0.65;
    if (brush == u"highlighter")
        return 0.38;
    return 1.0;
}

void strokeSegment(QImage &layer, const QString &brush, QPointF from, QPointF to,
                   const QColor &color, int size)
{
    QPainter painter(&layer);
    const qreal width = qMax(1, size);

    if (brush == u"pencil" || brush == u"eraser") {
        // Bordi netti, senza antialias.
        const Qt::PenCapStyle cap = brush == u"eraser" ? Qt::SquareCap : Qt::RoundCap;
        painter.setPen(QPen(color, width, Qt::SolidLine, cap, Qt::RoundJoin));
        const QPoint a(qFloor(from.x()), qFloor(from.y()));
        const QPoint b(qFloor(to.x()), qFloor(to.y()));
        if (a == b)
            painter.drawPoint(a);
        else
            painter.drawLine(a, b);
    } else if (brush == u"spray") {
        auto *rng = QRandomGenerator::global();
        const qreal radius = width * 1.5;
        for (int i = 0; i < qMax(12, size * 2); ++i) {
            const qreal a = rng->generateDouble() * 2 * M_PI;
            const qreal d = std::sqrt(rng->generateDouble()) * radius;
            painter.fillRect(QRectF(to.x() + d * qCos(a), to.y() + d * qSin(a), 1, 1), color);
        }
    } else if (brush == u"calligraphy") {
        // Pennino piatto inclinato di 45°.
        painter.setRenderHint(QPainter::Antialiasing);
        const QPointF nib(width * 0.5, -width * 0.5);
        painter.setPen(QPen(color, 1.5, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
        painter.setBrush(color);
        painter.drawPolygon(QPolygonF({from - nib, from + nib, to + nib, to - nib}),
                            Qt::WindingFill);
    } else {
        painter.setRenderHint(QPainter::Antialiasing);
        const bool highlighter = brush == u"highlighter";
        painter.setPen(QPen(color, highlighter ? width * 3 : width, Qt::SolidLine,
                            highlighter ? Qt::SquareCap : Qt::RoundCap, Qt::RoundJoin));
        if (from == to)
            painter.drawPoint(from);
        else
            painter.drawLine(from, to);
    }
}

} // namespace PaintEngine
