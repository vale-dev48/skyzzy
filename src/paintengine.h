#pragma once

#include <QColor>
#include <QImage>
#include <QPainter>
#include <QPainterPath>
#include <QString>

namespace PaintEngine {

// Riempimento a secchiello (immagine a 32 bit). Ritorna il rettangolo modificato.
QRect floodFill(QImage &image, QPoint start, const QColor &color);

// Percorso di una forma ("line", "rect", "ellipse", ...) tra due punti.
QPainterPath shapePath(const QString &shape, QPointF from, QPointF to);

// Shift premuto: linee a 45°, forme con lati uguali.
QPointF constrain(const QString &shape, QPointF from, QPointF to);

// Un segmento di pennellata sul livello temporaneo.
void strokeSegment(QImage &layer, const QString &brush, QPointF from, QPointF to,
                   const QColor &color, int size);

qreal brushOpacity(const QString &brush);

} // namespace PaintEngine
