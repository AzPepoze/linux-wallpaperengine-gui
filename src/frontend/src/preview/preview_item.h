#pragma once

#include "preview_animation.h"

#include <QByteArray>
#include <QPointer>
#include <QQuickItem>
#include <QString>
#include <QUrl>

#include <functional>
#include <optional>

class PreviewPlayer;
class QNetworkReply;

// ============================
// Types
// ============================

// Draws one GIF frame at a time as its own texture, so playback is not limited by the GPU texture size.
class PreviewItem : public QQuickItem {
    Q_OBJECT
    Q_PROPERTY(QUrl gifSource READ gifSource WRITE setGifSource NOTIFY gifSourceChanged)
    Q_PROPERTY(QUrl animatedSource READ gifSource WRITE setGifSource NOTIFY gifSourceChanged)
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

    QUrl gifSource() const;
    void setGifSource(const QUrl &url);
    int fillMode() const;
    void setFillMode(int value);
    bool active() const;
    void setActive(bool value);

    bool ready() const;
    bool playing() const;
    int currentFrame() const;
    int frameCount() const;

  signals:
    void gifSourceChanged();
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
    void markRequested(const QSize &target);
    void startGifLoad();
    void abortGifLoad();
    void resetPlayback();
    void deliverAnimation(const DecodedAnimationPtr &animation, const QString &key,
                          const std::optional<PlaybackState> &restoredPlayback);
    void advancePlayback(qint64 deltaMs);

    QPointer<PreviewPlayer> m_player;
    QUrl m_gifSource;
    QByteArray m_gifBytes;
    QUrl m_gifBytesSource;
    QUrl m_gifFailedSource;
    QPointer<QNetworkReply> m_gifReply;
    int m_fillMode = PreserveAspectCrop;
    bool m_active = false;
    bool m_attached = false;
    bool m_onScreen = false;
    QUrl m_requestedGifSource;
    QSize m_requestedGifSize;
    DecodedAnimationPtr m_animation;
    QString m_animationKey;
    PlaybackState m_playback;
};
