#pragma once

#include "preview_animation.h"
#include "preview_frame_cache.h"

#include <QByteArray>
#include <QElapsedTimer>
#include <QHash>
#include <QList>
#include <QThreadPool>
#include <QTimer>
#include <QUrl>

class PreviewItem;

// ============================
// Types
// ============================

// One clock, one decode queue and one frame cache shared by every PreviewItem.
class PreviewPlayer : public QObject {
    Q_OBJECT
    Q_PROPERTY(int playingCount READ playingCount NOTIFY playingCountChanged)

  public:
    static PreviewPlayer *instance();

    PreviewPlayer(qint64 cacheBytes, int decodeThreads, QObject *parent = nullptr);
    ~PreviewPlayer() override;

    void requestGif(PreviewItem *item, const QUrl &source, const QByteArray &bytes, const QSize &targetSize);
    void requestLocalGif(PreviewItem *item, const QUrl &source, const QString &path, const QSize &targetSize);
    void cancel(PreviewItem *item);
    void savePlayback(PreviewItem *item);
    void track(PreviewItem *item);
    void forget(PreviewItem *item);
    void attach(PreviewItem *item);
    void detach(PreviewItem *item);

    int playingCount() const;
    int pendingCount() const;

  signals:
    void playingCountChanged();

  private:
    struct LoadRequest {
        PreviewItem *item = nullptr;
        QSize targetSize;
        QUrl gifSource;
        QByteArray gifBytes;
        QString gifPath;
    };

    struct InFlight {
        QList<PreviewItem *> waiters;
    };

    void tick();
    void startClock();
    void stopClockIfIdle();
    void enqueue(const LoadRequest &load);
    void pump();
    void deliver(PreviewItem *item, const QString &key, const DecodedAnimationPtr &animation);
    void startDecode(const QString &key, const LoadRequest &request);
    void finishDecode(const QString &key, const DecodedAnimationPtr &animation);

    QTimer m_clock;
    QElapsedTimer m_frameTimer;
    QList<PreviewItem *> m_tracked;
    QList<PreviewItem *> m_playing;
    QList<LoadRequest> m_queue;
    QHash<QString, InFlight> m_inFlight;
    PreviewFrameCache m_cache;
    QHash<QString, PlaybackState> m_savedPlayback;
    QThreadPool m_pool;
    int m_decodeLimit = 0;
    int m_activeDecodes = 0;
};
