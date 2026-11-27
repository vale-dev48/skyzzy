#pragma once

#include <QFont>
#include <QImage>
#include <QQuickItem>
#include <QUrl>
#include <QtQml/qqmlregistration.h>

// Documento + strumenti. La dimensione dell'item è imageSize * zoom (la imposta il QML).
class CanvasItem : public QQuickItem
{
    Q_OBJECT
    QML_ELEMENT

    Q_PROPERTY(QString tool READ tool WRITE setTool NOTIFY toolChanged)
    Q_PROPERTY(QString brush MEMBER m_brush NOTIFY brushChanged)
    Q_PROPERTY(QString shape MEMBER m_shape NOTIFY shapeChanged)
    Q_PROPERTY(QString fillMode MEMBER m_fillMode NOTIFY fillModeChanged)
    Q_PROPERTY(int strokeSize MEMBER m_size NOTIFY strokeSizeChanged)
    Q_PROPERTY(QColor primaryColor MEMBER m_primary NOTIFY primaryColorChanged)
    Q_PROPERTY(QColor secondaryColor MEMBER m_secondary NOTIFY secondaryColorChanged)
    Q_PROPERTY(qreal zoom MEMBER m_zoom NOTIFY zoomChanged)

    Q_PROPERTY(QSize imageSize READ imageSize NOTIFY imageSizeChanged)
    Q_PROPERTY(QRect selectionRect READ selectionRect NOTIFY selectionChanged)
    Q_PROPERTY(bool hasSelection READ hasSelection NOTIFY selectionChanged)
    Q_PROPERTY(bool canUndo READ canUndo NOTIFY historyChanged)
    Q_PROPERTY(bool canRedo READ canRedo NOTIFY historyChanged)
    Q_PROPERTY(bool modified READ modified NOTIFY modifiedChanged)
    Q_PROPERTY(QPoint cursorPosition READ cursorPosition NOTIFY cursorChanged)
    Q_PROPERTY(bool cursorInside READ cursorInside NOTIFY cursorChanged)
    Q_PROPERTY(QUrl fileUrl READ fileUrl NOTIFY fileUrlChanged)
    Q_PROPERTY(QString fileName READ fileName NOTIFY fileUrlChanged)

public:
    explicit CanvasItem(QQuickItem *parent = nullptr);

    QString tool() const { return m_tool; }
    void setTool(const QString &tool);
    QSize imageSize() const { return m_image.size(); }
    QRect selectionRect() const { return m_selection; }
    bool hasSelection() const { return !m_selection.isEmpty(); }
    bool canUndo() const { return !m_undo.isEmpty(); }
    bool canRedo() const { return !m_redo.isEmpty(); }
    bool modified() const { return m_modified; }
    QPoint cursorPosition() const { return m_cursor; }
    bool cursorInside() const { return m_cursorInside; }
    QUrl fileUrl() const { return m_fileUrl; }
    QString fileName() const;

    Q_INVOKABLE void newImage(int width, int height);
    Q_INVOKABLE bool load(const QUrl &url);
    Q_INVOKABLE bool save(const QUrl &url);

    Q_INVOKABLE void undo();
    Q_INVOKABLE void redo();

    Q_INVOKABLE void selectAll();
    Q_INVOKABLE void deselect();
    Q_INVOKABLE void deleteSelection();
    Q_INVOKABLE void copy();
    Q_INVOKABLE void cut();
    Q_INVOKABLE void paste();
    Q_INVOKABLE void crop();

    Q_INVOKABLE void resizeCanvas(int width, int height);
    Q_INVOKABLE void scaleImage(int width, int height);
    Q_INVOKABLE void rotate(int degrees);
    Q_INVOKABLE void flip(bool horizontal);
    Q_INVOKABLE void invertColors();
    Q_INVOKABLE void clearImage();

    Q_INVOKABLE void commitText(qreal x, qreal y, qreal width, const QString &text,
                                const QFont &font);
    Q_INVOKABLE void swapColors();
    Q_INVOKABLE void drawDemo();

signals:
    void toolChanged();
    void brushChanged();
    void shapeChanged();
    void fillModeChanged();
    void strokeSizeChanged();
    void primaryColorChanged();
    void secondaryColorChanged();
    void zoomChanged();
    void imageSizeChanged();
    void selectionChanged();
    void historyChanged();
    void modifiedChanged();
    void cursorChanged();
    void fileUrlChanged();

    void textRequested(qreal x, qreal y);
    void zoomRequested(int direction);
    void errorOccurred(const QString &message);

protected:
    QSGNode *updatePaintNode(QSGNode *oldNode, UpdatePaintNodeData *) override;
    void mousePressEvent(QMouseEvent *event) override;
    void mouseMoveEvent(QMouseEvent *event) override;
    void mouseReleaseEvent(QMouseEvent *event) override;
    void mouseUngrabEvent() override;
    void hoverMoveEvent(QHoverEvent *event) override;
    void hoverLeaveEvent(QHoverEvent *event) override;

private:
    enum class Drag { None, Stroke, Shape, Select, Move, Pick };

    QPointF toImage(QPointF itemPos) const;
    void setCursorPosition(QPointF imagePos, bool inside);
    void pushUndo();
    void setModified(bool modified);
    void replaceImage(const QImage &image);
    void commitFloating();
    void liftSelection();
    void setSelection(const QRect &rect);
    void refresh();
    void pickColor(QPointF pos);
    void drawShape(QPainter &painter, QPointF from, QPointF to) const;
    void finishDrag();

    QImage m_image;
    QImage m_layer;     // pennellata o forma in corso
    qreal m_layerOpacity = 1.0;
    QImage m_floating;  // selezione sollevata o incollata

    QList<QImage> m_undo;
    QList<QImage> m_redo;
    bool m_modified = false;
    QUrl m_fileUrl;

    QString m_tool = QStringLiteral("brush");
    QString m_brush = QStringLiteral("round");
    QString m_shape = QStringLiteral("rect");
    QString m_fillMode = QStringLiteral("outline");
    int m_size = 6;
    QColor m_primary = QColor(0x1f, 0x1f, 0x1f);
    QColor m_secondary = Qt::white;
    qreal m_zoom = 1.0;

    QRect m_selection;
    Drag m_drag = Drag::None;
    Qt::MouseButton m_button = Qt::NoButton;
    QPointF m_start;
    QPointF m_last;
    QPoint m_moveOffset;
    QPoint m_cursor;
    bool m_cursorInside = false;
    bool m_dirty = true;
};
