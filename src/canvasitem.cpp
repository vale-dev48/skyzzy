#include "canvasitem.h"
#include "paintengine.h"

#include <QClipboard>
#include <QGuiApplication>
#include <QImageReader>
#include <QImageWriter>
#include <QQuickWindow>
#include <QSGSimpleTextureNode>
#include <QTextOption>
#include <QtMath>

namespace {
constexpr int kMaxSide = 8000;
constexpr int kMaxUndo = 60;
constexpr qsizetype kMaxUndoBytes = qsizetype(600) * 1024 * 1024;
constexpr auto kFormat = QImage::Format_ARGB32_Premultiplied;

QImage blank(QSize size, const QColor &color)
{
    QImage image(size, kFormat);
    image.fill(color);
    return image;
}

int clampSide(int value) { return qBound(1, value, kMaxSide); }
} // namespace

CanvasItem::CanvasItem(QQuickItem *parent)
    : QQuickItem(parent)
{
    setFlag(ItemHasContents);
    setAcceptedMouseButtons(Qt::LeftButton | Qt::RightButton);
    setAcceptHoverEvents(true);
    m_image = blank({1100, 640}, Qt::white);

    auto repaint = [this] { update(); };
    connect(this, &QQuickItem::widthChanged, this, repaint);
    connect(this, &QQuickItem::heightChanged, this, repaint);
    // Il filtro (nearest/linear) dipende dallo zoom.
    connect(this, &CanvasItem::zoomChanged, this, repaint);
}

QString CanvasItem::fileName() const
{
    return m_fileUrl.isEmpty() ? QStringLiteral("Senza titolo") : m_fileUrl.fileName();
}

void CanvasItem::setTool(const QString &tool)
{
    if (tool == m_tool)
        return;
    finishDrag();
    if (m_tool == u"select")
        deselect();
    m_tool = tool;
    emit toolChanged();
}

// ---- Rendering -------------------------------------------------------------

void CanvasItem::refresh()
{
    m_dirty = true;
    update();
}

QSGNode *CanvasItem::updatePaintNode(QSGNode *oldNode, UpdatePaintNodeData *)
{
    auto *node = static_cast<QSGSimpleTextureNode *>(oldNode);
    if (!node) {
        node = new QSGSimpleTextureNode;
        node->setOwnsTexture(true);
        m_dirty = true;
    }
    if (m_dirty) {
        QImage frame = m_image;
        if (!m_layer.isNull() || !m_floating.isNull()) {
            QPainter painter(&frame);
            if (!m_floating.isNull())
                painter.drawImage(m_selection.topLeft(), m_floating);
            if (!m_layer.isNull()) {
                painter.setOpacity(m_layerOpacity);
                painter.drawImage(0, 0, m_layer);
            }
        }
        node->setTexture(window()->createTextureFromImage(frame));
        m_dirty = false;
    }
    node->setFiltering(m_zoom >= 1.0 ? QSGTexture::Nearest : QSGTexture::Linear);
    node->setRect(boundingRect());
    return node;
}

// ---- Cronologia ------------------------------------------------------------

void CanvasItem::setModified(bool modified)
{
    if (m_modified == modified)
        return;
    m_modified = modified;
    emit modifiedChanged();
}

void CanvasItem::pushUndo()
{
    m_undo.append(m_image);
    qsizetype bytes = 0;
    for (const QImage &image : std::as_const(m_undo))
        bytes += image.sizeInBytes();
    while (m_undo.size() > 1 && (m_undo.size() > kMaxUndo || bytes > kMaxUndoBytes))
        bytes -= m_undo.takeFirst().sizeInBytes();
    m_redo.clear();
    setModified(true);
    emit historyChanged();
}

void CanvasItem::replaceImage(const QImage &image)
{
    const bool resized = image.size() != m_image.size();
    m_image = image;
    if (resized)
        emit imageSizeChanged();
    refresh();
}

void CanvasItem::undo()
{
    finishDrag();
    if (m_undo.isEmpty())
        return;
    // Prima si fissa la selezione sollevata, così "Ripeti" la ritrova al suo posto.
    deselect();
    m_redo.append(m_image);
    replaceImage(m_undo.takeLast());
    setModified(true);
    emit historyChanged();
}

void CanvasItem::redo()
{
    finishDrag();
    if (m_redo.isEmpty())
        return;
    deselect();
    m_undo.append(m_image);
    replaceImage(m_redo.takeLast());
    setModified(true);
    emit historyChanged();
}

// ---- File ------------------------------------------------------------------

void CanvasItem::newImage(int width, int height)
{
    finishDrag();
    m_floating = {};
    setSelection({});
    m_undo.clear();
    m_redo.clear();
    replaceImage(blank({clampSide(width), clampSide(height)}, Qt::white));
    m_fileUrl.clear();
    setModified(false);
    emit historyChanged();
    emit fileUrlChanged();
}

bool CanvasItem::load(const QUrl &url)
{
    QImageReader reader(url.toLocalFile());
    reader.setAutoTransform(true);
    const QSize size = reader.size();
    if (size.width() > kMaxSide || size.height() > kMaxSide) {
        emit errorOccurred(QStringLiteral("Immagine troppo grande (massimo %1 px per lato).")
                               .arg(kMaxSide));
        return false;
    }
    const QImage source = reader.read();
    if (source.isNull()) {
        emit errorOccurred(QStringLiteral("Impossibile aprire il file: %1")
                               .arg(reader.errorString()));
        return false;
    }
    QImage image = blank(source.size(), Qt::white);
    {
        QPainter painter(&image);
        painter.drawImage(0, 0, source);
    }
    newImage(image.width(), image.height());
    replaceImage(image);
    m_fileUrl = url;
    emit fileUrlChanged();
    return true;
}

bool CanvasItem::save(const QUrl &url)
{
    finishDrag();
    commitFloating();
    QString path = url.toLocalFile();
    QUrl target = url;
    if (!path.section(u'/', -1).contains(u'.')) {
        path += QStringLiteral(".png");
        target = QUrl::fromLocalFile(path);
    }
    QImageWriter writer(path);
    if (!writer.write(m_image)) {
        emit errorOccurred(QStringLiteral("Impossibile salvare: %1").arg(writer.errorString()));
        return false;
    }
    m_fileUrl = target;
    setModified(false);
    emit fileUrlChanged();
    return true;
}

// ---- Selezione e appunti ---------------------------------------------------

void CanvasItem::setSelection(const QRect &rect)
{
    if (m_selection == rect)
        return;
    m_selection = rect;
    emit selectionChanged();
}

void CanvasItem::liftSelection()
{
    if (!m_floating.isNull() || m_selection.isEmpty())
        return;
    pushUndo();
    m_floating = m_image.copy(m_selection);
    QPainter painter(&m_image);
    painter.fillRect(m_selection, m_secondary);
    painter.end();
    refresh();
}

void CanvasItem::commitFloating()
{
    if (m_floating.isNull())
        return;
    QPainter painter(&m_image);
    painter.drawImage(m_selection.topLeft(), m_floating);
    painter.end();
    m_floating = {};
    refresh();
}

void CanvasItem::selectAll()
{
    finishDrag();
    commitFloating();
    setTool(QStringLiteral("select"));
    setSelection(m_image.rect());
}

void CanvasItem::deselect()
{
    commitFloating();
    setSelection({});
}

void CanvasItem::deleteSelection()
{
    finishDrag();
    if (m_selection.isEmpty())
        return;
    if (m_floating.isNull()) {
        pushUndo();
        QPainter painter(&m_image);
        painter.fillRect(m_selection, m_secondary);
    } else {
        m_floating = {};
        setModified(true);
    }
    setSelection({});
    refresh();
}

void CanvasItem::copy()
{
    finishDrag();
    QImage image = m_image;
    if (!m_floating.isNull())
        image = m_floating;
    else if (!m_selection.isEmpty())
        image = m_image.copy(m_selection);
    QGuiApplication::clipboard()->setImage(image);
}

void CanvasItem::cut()
{
    if (m_selection.isEmpty())
        return;
    copy();
    deleteSelection();
}

void CanvasItem::paste()
{
    finishDrag();
    const QImage clip = QGuiApplication::clipboard()->image();
    if (clip.isNull())
        return;
    setTool(QStringLiteral("select"));
    deselect();
    pushUndo();

    const QSize needed = m_image.size().expandedTo(clip.size()).boundedTo({kMaxSide, kMaxSide});
    if (needed != m_image.size()) {
        QImage bigger = blank(needed, m_secondary);
        QPainter painter(&bigger);
        painter.drawImage(0, 0, m_image);
        painter.end();
        replaceImage(bigger);
    }
    m_floating = clip.convertToFormat(kFormat);
    setSelection(QRect({0, 0}, m_floating.size()));
    refresh();
}

void CanvasItem::crop()
{
    finishDrag();
    commitFloating();
    const QRect area = m_selection & m_image.rect();
    if (area.isEmpty())
        return;
    pushUndo();
    setSelection({});
    replaceImage(m_image.copy(area));
}

// ---- Operazioni sull'immagine ----------------------------------------------

void CanvasItem::resizeCanvas(int width, int height)
{
    finishDrag();
    deselect();
    const QSize size(clampSide(width), clampSide(height));
    if (size == m_image.size())
        return;
    pushUndo();
    QImage image = blank(size, m_secondary);
    QPainter painter(&image);
    painter.drawImage(0, 0, m_image);
    painter.end();
    replaceImage(image);
}

void CanvasItem::scaleImage(int width, int height)
{
    finishDrag();
    deselect();
    const QSize size(clampSide(width), clampSide(height));
    if (size == m_image.size())
        return;
    pushUndo();
    replaceImage(m_image.scaled(size, Qt::IgnoreAspectRatio, Qt::SmoothTransformation)
                     .convertToFormat(kFormat));
}

void CanvasItem::rotate(int degrees)
{
    finishDrag();
    deselect();
    pushUndo();
    replaceImage(m_image.transformed(QTransform().rotate(degrees)).convertToFormat(kFormat));
}

void CanvasItem::flip(bool horizontal)
{
    finishDrag();
    deselect();
    pushUndo();
    replaceImage(m_image.flipped(horizontal ? Qt::Horizontal : Qt::Vertical));
}

void CanvasItem::invertColors()
{
    finishDrag();
    deselect();
    pushUndo();
    QImage image = m_image;
    image.invertPixels(QImage::InvertRgb);
    replaceImage(image);
}

void CanvasItem::clearImage()
{
    finishDrag();
    m_floating = {};
    setSelection({});
    pushUndo();
    replaceImage(blank(m_image.size(), m_secondary));
}

void CanvasItem::commitText(qreal x, qreal y, qreal width, const QString &text,
                            const QFont &font)
{
    if (text.trimmed().isEmpty())
        return;
    pushUndo();
    QPainter painter(&m_image);
    painter.setRenderHint(QPainter::TextAntialiasing);
    painter.setFont(font);
    painter.setPen(m_primary);
    QTextOption wrap;
    wrap.setWrapMode(QTextOption::WrapAtWordBoundaryOrAnywhere);
    painter.drawText(QRectF(x, y, width, kMaxSide), text, wrap);
    painter.end();
    refresh();
}

void CanvasItem::swapColors()
{
    std::swap(m_primary, m_secondary);
    emit primaryColorChanged();
    emit secondaryColorChanged();
}

void CanvasItem::drawDemo()
{
    pushUndo();
    QPainter painter(&m_image);
    painter.setRenderHint(QPainter::Antialiasing);
    const QList<std::pair<QString, QColor>> shapes = {
        {"ellipse", QColor("#4285f4")}, {"star", QColor("#fbbc04")},
        {"heart", QColor("#ea4335")}, {"hexagon", QColor("#34a853")}};
    int x = 120;
    for (const auto &[shape, color] : shapes) {
        painter.fillPath(PaintEngine::shapePath(shape, QPointF(x, 170), QPointF(x + 170, 340)),
                         color);
        x += 230;
    }
    painter.setPen(QPen(QColor("#1f1f1f"), 7, Qt::SolidLine, Qt::RoundCap));
    QPainterPath wave(QPointF(140, 460));
    wave.cubicTo({330, 370}, {470, 560}, {650, 460});
    wave.cubicTo({780, 390}, {880, 480}, {960, 440});
    painter.drawPath(wave);
    painter.end();
    refresh();
}

// ---- Input -----------------------------------------------------------------

QPointF CanvasItem::toImage(QPointF itemPos) const
{
    return itemPos / m_zoom;
}

void CanvasItem::setCursorPosition(QPointF imagePos, bool inside)
{
    m_cursor = QPoint(qFloor(imagePos.x()), qFloor(imagePos.y()));
    m_cursorInside = inside;
    emit cursorChanged();
}

void CanvasItem::pickColor(QPointF pos)
{
    const QPoint p(qFloor(pos.x()), qFloor(pos.y()));
    if (!m_image.rect().contains(p))
        return;
    const QColor color = m_image.pixelColor(p);
    if (m_button == Qt::RightButton) {
        m_secondary = color;
        emit secondaryColorChanged();
    } else {
        m_primary = color;
        emit primaryColorChanged();
    }
}

void CanvasItem::drawShape(QPainter &painter, QPointF from, QPointF to) const
{
    const bool right = m_button == Qt::RightButton;
    const QColor outline = right ? m_secondary : m_primary;
    const QColor inner = right ? m_primary : m_secondary;
    const QPainterPath path = PaintEngine::shapePath(m_shape, from, to);

    painter.setRenderHint(QPainter::Antialiasing);
    if (m_shape != u"line" && m_fillMode == u"fill") {
        painter.fillPath(path, outline);
        return;
    }
    if (m_shape != u"line" && m_fillMode == u"both")
        painter.fillPath(path, inner);
    painter.strokePath(path, QPen(outline, qMax(1, m_size), Qt::SolidLine, Qt::RoundCap,
                                  Qt::RoundJoin));
}

void CanvasItem::mousePressEvent(QMouseEvent *event)
{
    if (m_drag != Drag::None)
        return;
    forceActiveFocus();
    setKeepMouseGrab(true);

    const QPointF pos = toImage(event->position());
    const QPoint pixel(qFloor(pos.x()), qFloor(pos.y()));
    m_button = event->button();
    m_start = m_last = pos;
    const QColor color = m_button == Qt::RightButton ? m_secondary : m_primary;

    if (m_tool == u"pencil" || m_tool == u"brush" || m_tool == u"eraser") {
        const QString brush = m_tool == u"brush" ? m_brush : m_tool;
        m_drag = Drag::Stroke;
        m_layer = blank(m_image.size(), Qt::transparent);
        m_layerOpacity = PaintEngine::brushOpacity(brush);
        PaintEngine::strokeSegment(m_layer, brush, pos, pos,
                                   m_tool == u"eraser" ? m_secondary : color, m_size);
        refresh();
    } else if (m_tool == u"shape") {
        m_drag = Drag::Shape;
        m_layerOpacity = 1.0;
    } else if (m_tool == u"fill") {
        if (m_image.rect().contains(pixel) && m_image.pixelColor(pixel) != color) {
            pushUndo();
            PaintEngine::floodFill(m_image, pixel, color);
            refresh();
        }
    } else if (m_tool == u"picker") {
        m_drag = Drag::Pick;
        pickColor(pos);
    } else if (m_tool == u"select") {
        if (m_selection.contains(pixel)) {
            liftSelection();
            m_drag = Drag::Move;
            m_moveOffset = pixel - m_selection.topLeft();
        } else {
            deselect();
            m_drag = Drag::Select;
        }
    } else if (m_tool == u"text") {
        emit textRequested(pos.x(), pos.y());
    } else if (m_tool == u"zoom") {
        emit zoomRequested(m_button == Qt::RightButton ? -1 : 1);
    }
    event->accept();
}

void CanvasItem::mouseMoveEvent(QMouseEvent *event)
{
    QPointF pos = toImage(event->position());
    setCursorPosition(pos, contains(event->position()));

    switch (m_drag) {
    case Drag::Stroke: {
        const QString brush = m_tool == u"brush" ? m_brush : m_tool;
        const QColor color = m_tool == u"eraser" || m_button == Qt::RightButton ? m_secondary
                                                                               : m_primary;
        PaintEngine::strokeSegment(m_layer, brush, m_last, pos, color, m_size);
        refresh();
        break;
    }
    case Drag::Shape:
        if (event->modifiers() & Qt::ShiftModifier)
            pos = PaintEngine::constrain(m_shape, m_start, pos);
        m_layer = blank(m_image.size(), Qt::transparent);
        {
            QPainter painter(&m_layer);
            drawShape(painter, m_start, pos);
        }
        refresh();
        break;
    case Drag::Select: {
        const QPoint a(qRound(m_start.x()), qRound(m_start.y()));
        const QPoint b(qRound(pos.x()), qRound(pos.y()));
        const QRect rect(QPoint(qMin(a.x(), b.x()), qMin(a.y(), b.y())),
                         QSize(qAbs(a.x() - b.x()), qAbs(a.y() - b.y())));
        setSelection(rect & m_image.rect());
        break;
    }
    case Drag::Move:
        m_selection.moveTopLeft(QPoint(qFloor(pos.x()), qFloor(pos.y())) - m_moveOffset);
        emit selectionChanged();
        refresh();
        break;
    case Drag::Pick:
        pickColor(pos);
        break;
    case Drag::None:
        break;
    }
    m_last = pos;
}

void CanvasItem::finishDrag()
{
    if ((m_drag == Drag::Stroke || m_drag == Drag::Shape) && !m_layer.isNull()) {
        pushUndo();
        QPainter painter(&m_image);
        painter.setOpacity(m_layerOpacity);
        painter.drawImage(0, 0, m_layer);
        painter.end();
        refresh();
    }
    m_layer = {};
    m_drag = Drag::None;
}

void CanvasItem::mouseReleaseEvent(QMouseEvent *event)
{
    if (event->button() == m_button)
        finishDrag();
}

void CanvasItem::mouseUngrabEvent()
{
    finishDrag();
}

void CanvasItem::hoverMoveEvent(QHoverEvent *event)
{
    setCursorPosition(toImage(event->position()), true);
}

void CanvasItem::hoverLeaveEvent(QHoverEvent *)
{
    setCursorPosition({}, false);
}
