#include "preview_frame_cache.h"

// ============================
// Main logic
// ============================

PreviewFrameCache::PreviewFrameCache(qint64 budgetBytes) : m_budgetBytes(budgetBytes) {}

PreviewFramesPtr PreviewFrameCache::find(const QString &key) {
    const auto found = m_index.find(key);
    if (found == m_index.end()) {
        return nullptr;
    }
    m_order.splice(m_order.begin(), m_order, found.value());
    return found.value()->frames;
}

void PreviewFrameCache::insert(const QString &key, PreviewFramesPtr frames) {
    if (!frames || frames->empty()) {
        return;
    }
    const auto found = m_index.find(key);
    if (found != m_index.end()) {
        m_bytes -= found.value()->bytes;
        m_order.erase(found.value());
        m_index.erase(found);
    }
    const qint64 bytes = framesBytes(*frames);
    m_order.push_front(Entry{key, std::move(frames), bytes});
    m_index.insert(key, m_order.begin());
    m_bytes += bytes;
    evictToBudget();
}

qint64 PreviewFrameCache::bytes() const {
    return m_bytes;
}

int PreviewFrameCache::count() const {
    return static_cast<int>(m_order.size());
}

void PreviewFrameCache::evictToBudget() {
    while (m_bytes > m_budgetBytes && !m_order.empty()) {
        const Entry &oldest = m_order.back();
        m_bytes -= oldest.bytes;
        m_index.remove(oldest.key);
        m_order.pop_back();
    }
}
