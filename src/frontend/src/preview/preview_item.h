#pragma once

#include "preview_strip.h"

#include <QQuickItem>

#include <functional>

class PreviewPlayer;

// ============================
// Types
// ============================

// Draws one strip frame at a time as its own texture, so strips are not limited by the GPU texture size.
class PreviewItem : public QQuickItem {
    Q_OBJECT
    Q_PROPERTY(QUrl stripSource READ stripSource WRITE setStripSource NOTIFY stripSourceChanged)
    Q_PROPERTY(int stripFrameWidth READ stripFrameWidth WRITE setStripFrameWidth NOTIFY stripFrameWidthChanged)
    Q_PROPERTY(int stripFrameHeight READ stripFrameHeight WRITE setStripFrameHeight NOTIFY stripFrameHeightChanged)
    Q_PROPERTY(int stripFrameCount READ stripFrameCount WRITE setStripFrameCount NOTIFY stripFrameCountChanged)
    Q_PROPERTY(int stripFrameDurationMs READ stripFrameDurationMs WRITE setStripFrameDurationMs NOTIFY
                   stripFrameDurationMsChanged)
    Q_PROPERTY(int stripLoops READ stripLoops WRITE setStripLoops NOTIFY stripLoopsChanged)
    Q_PROPERTY(int fillMode READ fillMode WRITE setFillMode NOTIFY fillModeChanged)
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
    Q_PROPERTY(bool ready READ ready NOTIFY readyChanged)
    Q_PROPERTY(bool playing READ playing NOTIFY playingChanged)
    Q_PROPERTY(int currentFrame READ currentFrame NOTIFY currentFrameChanged)
    Q_PROPERTY(int frameCount READ frameCount NOTIFY frameCountChanged)

  public:
    // Same values as Image.PreserveAspectFit and Image.PreserveAspectCrop in QML.
    enum FillMode { PreserveAspectFit = 1, PreserveAspectCrop = 2 };

    explicit PreviewItem(QQuickItem *parent = nullptr);
    ~PreviewItem() override;

    QUrl stripSource() const;
    void setStripSource(const QUrl &url);
    int stripFrameWidth() const;
    void setStripFrameWidth(int value);
    int stripFrameHeight() const;
    void setStripFrameHeight(int value);
    int stripFrameCount() const;
    void setStripFrameCount(int value);
    int stripFrameDurationMs() const;
    void setStripFrameDurationMs(int value);
    int stripLoops() const;
    void setStripLoops(int value);
    int fillMode() const;
    void setFillMode(int value);
    bool active() const;
    void setActive(bool value);

    bool ready() const;
    bool playing() const;
    int currentFrame() const;
    int frameCount() const;

  signals:
    void stripSourceChanged();
    void stripFrameWidthChanged();
    void stripFrameHeightChanged();
    void stripFrameCountChanged();
    void stripFrameDurationMsChanged();
    void stripLoopsChanged();
    void fillModeChanged();
    void activeChanged();
    void readyChanged();
    void playingChanged();
    void currentFrameChanged();
    void frameCountChanged();

  protected:
    QSGNode *updatePaintNode(QSGNode *oldNode, UpdatePaintNodeData *data) override;
    void geometryChange(const QRectF &newGeometry, const QRectF &oldGeometry) override;

  private:
    friend class PreviewPlayer;

    struct Snapshot {
        bool ready = false;
        bool playing = false;
        int currentFrame = 0;
        int frameCount = 0;
    };

    Snapshot snapshot() const;
    void notifyChanges(const Snapshot &before);
    void mutate(const std::function<void()> &change);
    void reconcile();
    void refresh();
    void release();
    bool wantsPlayback() const;
    bool isInViewport() const;
    void syncViewport();
    void setOnScreen(bool onScreen);
    void leaveViewport();
    QSize targetSize() const;
    void requestFrames();
    void deliverFrames(const PreviewFramesPtr &frames);
    void advancePlayback(qint64 deltaMs);

    PreviewPlayer *m_player = nullptr;
    StripLayout m_layout;
    QUrl m_stripSource;
    int m_fillMode = PreserveAspectCrop;
    bool m_active = false;
    bool m_attached = false;
    bool m_onScreen = false;
    StripLayout m_requestedLayout;
    QSize m_requestedSize;
    PreviewFramesPtr m_frames;
    PlaybackState m_playback;
};
