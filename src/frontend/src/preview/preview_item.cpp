#include "preview_item.h"

#include "preview_player.h"

#include <QFile>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QQmlEngine>
#include <QQuickWindow>
#include <QSGImageNode>
#include <QSGTexture>

#include <algorithm>
#include <memory>
#include <vector>

// ============================
// Config
// ============================

namespace {

constexpr qreal kUnitScale = 1.0;
constexpr char kQrcScheme[] = "qrc";

} // namespace

// ============================
// Types
// ============================

namespace {

// Owns one texture per frame, created on first use. Freed with the node on the render thread.
class PreviewNode : public QSGNode {
  public:
    explicit PreviewNode(QQuickWindow *window) : m_window(window), m_image(window->createImageNode()) {
        appendChildNode(m_image);
    }

    void show(const DecodedAnimationPtr &animation, int index, const QRectF &rect, const QRectF &source) {
        if (m_animation != animation) {
            m_animation = animation;
            m_textures.clear();
            m_textures.resize(animation->frames.size());
        }
        std::unique_ptr<QSGTexture> &texture = m_textures[index];
        if (!texture) {
            texture.reset(
                m_window->createTextureFromImage(animation->frames[index], QQuickWindow::TextureHasAlphaChannel));
        }
        m_image->setTexture(texture.get());
        m_image->setRect(rect);
        m_image->setSourceRect(source);
        m_image->setFiltering(QSGTexture::Linear);
    }

  private:
    QQuickWindow *m_window;
    QSGImageNode *m_image;
    DecodedAnimationPtr m_animation;
    std::vector<std::unique_ptr<QSGTexture>> m_textures;
};

struct FrameFit {
    QRectF rect;
    QRectF source;
};

} // namespace

// ============================
// Helpers
// ============================

namespace {

FrameFit cropFrame(const QSizeF &frame, const QSizeF &item) {
    const qreal scale = std::max(item.width() / frame.width(), item.height() / frame.height());
    const QSizeF visible(item.width() / scale, item.height() / scale);
    const QRectF source((frame.width() - visible.width()) / 2, (frame.height() - visible.height()) / 2, visible.width(),
                        visible.height());
    return {QRectF(QPointF(0, 0), item), source};
}

FrameFit fitFrame(const QSizeF &frame, const QSizeF &item) {
    const qreal scale = std::min(item.width() / frame.width(), item.height() / frame.height());
    const QSizeF shown = frame * scale;
    const QPointF origin((item.width() - shown.width()) / 2, (item.height() - shown.height()) / 2);
    return {QRectF(origin, shown), QRectF(QPointF(0, 0), frame)};
}

FrameFit frameFit(const QSizeF &frame, const QSizeF &item, int fillMode) {
    if (fillMode == PreviewItem::PreserveAspectCrop) {
        return cropFrame(frame, item);
    }
    return fitFrame(frame, item);
}

int clampFrameIndex(int index, qsizetype count) {
    return std::clamp(index, 0, static_cast<int>(count) - 1);
}

QString localPathFor(const QUrl &url) {
    if (url.isLocalFile()) {
        return url.toLocalFile();
    }
    if (url.scheme() == QLatin1StringView(kQrcScheme)) {
        return url.path();
    }
    return {};
}

} // namespace

// ============================
// Main logic
// ============================

PreviewItem::PreviewItem(QQuickItem *parent) : QQuickItem(parent), m_player(PreviewPlayer::instance()) {
    setFlag(ItemHasContents, true);
    connect(this, &QQuickItem::visibleChanged, this, &PreviewItem::reconcile);
    connect(this, &QQuickItem::windowChanged, this, &PreviewItem::reconcile);
}

PreviewItem::~PreviewItem() {
    // ~QQuickItem emits windowChanged after this part is gone; drop the self-connections first.
    disconnect(this, nullptr, this, nullptr);
    release();
}

QUrl PreviewItem::stripSource() const {
    return m_stripSource;
}

void PreviewItem::setStripSource(const QUrl &url) {
    if (m_stripSource == url) {
        return;
    }
    mutate([this, url] {
        m_stripSource = url;
        m_layout.path = url.toLocalFile();
        resetPlayback();
    });
    emit stripSourceChanged();
}

int PreviewItem::stripFrameWidth() const {
    return m_layout.frameWidth;
}

void PreviewItem::setStripFrameWidth(int value) {
    if (m_layout.frameWidth == value) {
        return;
    }
    mutate([this, value] {
        m_layout.frameWidth = value;
        resetPlayback();
    });
    emit stripFrameWidthChanged();
}

int PreviewItem::stripFrameHeight() const {
    return m_layout.frameHeight;
}

void PreviewItem::setStripFrameHeight(int value) {
    if (m_layout.frameHeight == value) {
        return;
    }
    mutate([this, value] {
        m_layout.frameHeight = value;
        resetPlayback();
    });
    emit stripFrameHeightChanged();
}

int PreviewItem::stripFrameCount() const {
    return m_layout.frameCount;
}

void PreviewItem::setStripFrameCount(int value) {
    if (m_layout.frameCount == value) {
        return;
    }
    mutate([this, value] {
        m_layout.frameCount = value;
        resetPlayback();
    });
}

int PreviewItem::stripFrameDurationMs() const {
    return m_layout.frameDurationMs;
}

void PreviewItem::setStripFrameDurationMs(int value) {
    if (m_layout.frameDurationMs == value) {
        return;
    }
    mutate([this, value] { m_layout.frameDurationMs = value; });
    emit stripFrameDurationMsChanged();
}

int PreviewItem::stripLoops() const {
    return m_layout.loops;
}

void PreviewItem::setStripLoops(int value) {
    if (m_layout.loops == value) {
        return;
    }
    mutate([this, value] { m_layout.loops = value; });
    emit stripLoopsChanged();
}

QUrl PreviewItem::gifSource() const {
    return m_gifSource;
}

void PreviewItem::setGifSource(const QUrl &url) {
    if (m_gifSource == url) {
        return;
    }
    mutate([this, url] {
        m_gifSource = url;
        abortGifLoad();
        m_gifBytes.clear();
        m_gifBytesSource = QUrl();
        m_gifFailedSource = QUrl();
        resetPlayback();
    });
    emit gifSourceChanged();
}

int PreviewItem::fillMode() const {
    return m_fillMode;
}

void PreviewItem::setFillMode(int value) {
    if (m_fillMode == value) {
        return;
    }
    m_fillMode = value;
    update();
    emit fillModeChanged();
}

bool PreviewItem::active() const {
    return m_active;
}

void PreviewItem::setActive(bool value) {
    if (m_active == value) {
        return;
    }
    mutate([this, value] { m_active = value; });
    emit activeChanged();
}

bool PreviewItem::ready() const {
    return m_animation != nullptr;
}

bool PreviewItem::playing() const {
    return m_attached && m_onScreen && m_animation && m_animation->frames.size() > 1 && !m_playback.finished;
}

int PreviewItem::currentFrame() const {
    return m_playback.frame;
}

int PreviewItem::frameCount() const {
    if (m_animation) {
        return static_cast<int>(m_animation->frames.size());
    }
    return m_layout.frameCount;
}

QSGNode *PreviewItem::updatePaintNode(QSGNode *oldNode, UpdatePaintNodeData *) {
    if (!window() || size().isEmpty() || !m_animation || m_animation->frames.empty()) {
        delete oldNode;
        return nullptr;
    }
    auto *node = static_cast<PreviewNode *>(oldNode);
    if (!node) {
        node = new PreviewNode(window());
    }
    const QSizeF frameSize = m_animation->frames[0].size();
    const FrameFit fit = frameFit(frameSize, size(), m_fillMode);
    const int index = clampFrameIndex(m_playback.frame, static_cast<qsizetype>(m_animation->frames.size()));
    node->show(m_animation, index, fit.rect, fit.source);
    return node;
}

void PreviewItem::geometryChange(const QRectF &newGeometry, const QRectF &oldGeometry) {
    QQuickItem::geometryChange(newGeometry, oldGeometry);
    if (newGeometry.size() != oldGeometry.size()) {
        reconcile();
    }
}

PreviewItem::Snapshot PreviewItem::snapshot() const {
    return Snapshot{ready(), playing(), currentFrame(), frameCount()};
}

void PreviewItem::notifyChanges(const Snapshot &before) {
    const Snapshot after = snapshot();
    if (before.ready != after.ready) {
        emit readyChanged();
    }
    if (before.playing != after.playing) {
        emit playingChanged();
    }
    if (before.currentFrame != after.currentFrame) {
        emit currentFrameChanged();
    }
    if (before.frameCount != after.frameCount) {
        emit frameCountChanged();
    }
}

void PreviewItem::mutate(const std::function<void()> &change) {
    const Snapshot before = snapshot();
    change();
    refresh();
    notifyChanges(before);
}

void PreviewItem::reconcile() {
    const Snapshot before = snapshot();
    refresh();
    notifyChanges(before);
}

// Plays only while active, visible, in a window and with a valid strip or GIF.
void PreviewItem::refresh() {
    if (wantsPlayback()) {
        m_player->track(this);
    }
    syncViewport();
}

// Runs on every clock tick, so scrolling and relayout are picked up without a signal.
void PreviewItem::syncViewport() {
    if (!wantsPlayback()) {
        release();
        return;
    }
    setOnScreen(isInViewport());
}

void PreviewItem::setOnScreen(bool onScreen) {
    if (!onScreen) {
        leaveViewport();
        return;
    }
    if (!m_attached) {
        m_player->attach(this);
        m_attached = true;
    }
    m_onScreen = true;
    requestFrames();
}

// Culled cards drop their queued decode but keep decoded frames and the playhead, so resume needs no re-decode.
// The frames are shared with the player cache, so keeping them costs no extra copy.
void PreviewItem::leaveViewport() {
    if (m_attached) {
        m_player->detach(this);
        m_attached = false;
    }
    m_onScreen = false;
    m_player->cancel(this);
    abortGifLoad();
    m_gifFailedSource = QUrl();
}

void PreviewItem::release() {
    leaveViewport();
    m_player->forget(this);
}

bool PreviewItem::wantsPlayback() const {
    return m_active && isVisible() && window() && !size().isEmpty() && (m_layout.isValid() || !m_gifSource.isEmpty());
}

// Checks the window and every clipping ancestor, so a card inside a clipped face inside a GridView is culled too.
bool PreviewItem::isInViewport() const {
    if (!window()) {
        return false;
    }
    const QRectF itemRect = mapRectToScene(QRectF(QPointF(0, 0), size()));
    const QRectF windowRect(QPointF(0, 0), QSizeF(window()->size()));
    if (!windowRect.intersects(itemRect)) {
        return false;
    }
    for (const QQuickItem *ancestor = parentItem(); ancestor; ancestor = ancestor->parentItem()) {
        if (ancestor->clip() && !ancestor->mapRectToScene(ancestor->boundingRect()).intersects(itemRect)) {
            return false;
        }
    }
    return true;
}

QSize PreviewItem::targetSize() const {
    const qreal ratio = window() ? window()->effectiveDevicePixelRatio() : kUnitScale;
    return (size() * ratio).toSize();
}

void PreviewItem::requestFrames() {
    if (!m_onScreen) {
        return;
    }
    const QSize target = targetSize();
    if (m_layout.isValid()) {
        if (m_animation && m_layout == m_requestedLayout && target == m_requestedSize) {
            return;
        }
        if (!(m_layout == m_requestedLayout)) {
            resetPlayback();
        }
        m_requestedLayout = m_layout;
        m_requestedSize = target;
        m_player->request(this, m_layout, target);
        return;
    }
    if (m_gifSource.isEmpty()) {
        return;
    }
    if (!m_gifBytes.isEmpty() && m_gifBytesSource == m_gifSource) {
        if (m_animation && m_gifSource == m_requestedGifSource && target == m_requestedGifSize) {
            return;
        }
        if (m_gifSource != m_requestedGifSource) {
            resetPlayback();
        }
        m_requestedGifSource = m_gifSource;
        m_requestedGifSize = target;
        m_player->requestGif(this, m_gifSource, m_gifBytes, target);
        return;
    }
    if (m_gifReply || m_gifFailedSource == m_gifSource) {
        return;
    }
    startGifLoad();
}

void PreviewItem::startGifLoad() {
    const QUrl source = m_gifSource;
    const QString localPath = localPathFor(source);
    if (!localPath.isEmpty()) {
        QFile file(localPath);
        if (file.open(QIODevice::ReadOnly)) {
            m_gifBytes = file.readAll();
        }
        if (m_gifBytes.isEmpty()) {
            m_gifFailedSource = source;
            return;
        }
        m_gifBytesSource = source;
        requestFrames();
        return;
    }
    QQmlEngine *engine = qmlEngine(this);
    QNetworkAccessManager *manager = engine ? engine->networkAccessManager() : nullptr;
    if (!manager) {
        m_gifFailedSource = source;
        return;
    }
    QNetworkReply *reply = manager->get(QNetworkRequest(source));
    m_gifReply = reply;
    connect(reply, &QNetworkReply::finished, this, [this, reply, source] {
        if (m_gifReply != reply) {
            return;
        }
        m_gifReply = nullptr;
        const QByteArray bytes = reply->readAll();
        const bool loaded = reply->error() == QNetworkReply::NoError && !bytes.isEmpty();
        reply->deleteLater();
        if (source != m_gifSource) {
            return;
        }
        if (!loaded) {
            m_gifFailedSource = source;
            return;
        }
        m_gifBytes = bytes;
        m_gifBytesSource = source;
        if (m_onScreen) {
            requestFrames();
        }
    });
}

void PreviewItem::abortGifLoad() {
    QNetworkReply *reply = m_gifReply;
    m_gifReply = nullptr;
    if (!reply) {
        return;
    }
    disconnect(reply, &QNetworkReply::finished, this, nullptr);
    reply->abort();
    reply->deleteLater();
}

// Clears the shown texture and playhead now, so a reused item never paints the previous source.
void PreviewItem::resetPlayback() {
    m_player->savePlayback(this);
    m_animation.reset();
    m_animationKey.clear();
    m_playback = PlaybackState{};
    m_requestedLayout = StripLayout{};
    m_requestedSize = QSize();
    m_requestedGifSource = QUrl();
    m_requestedGifSize = QSize();
    update();
}

void PreviewItem::deliverAnimation(const DecodedAnimationPtr &animation, const QString &key,
                                   const std::optional<PlaybackState> &restoredPlayback) {
    const Snapshot before = snapshot();
    if (!animation || !animation->isValid()) {
        m_animation.reset();
        m_animationKey.clear();
        update();
        notifyChanges(before);
        return;
    }
    m_animation = animation;
    m_animationKey = key;
    if (restoredPlayback.has_value()) {
        m_playback = *restoredPlayback;
    }
    m_playback.frame = clampFrameIndex(m_playback.frame, static_cast<qsizetype>(animation->frames.size()));
    update();
    notifyChanges(before);
}

void PreviewItem::advancePlayback(qint64 deltaMs) {
    const Snapshot before = snapshot();
    if (m_animation && m_onScreen && stepPlayback(m_playback, deltaMs, *m_animation)) {
        update();
    }
    notifyChanges(before);
}
