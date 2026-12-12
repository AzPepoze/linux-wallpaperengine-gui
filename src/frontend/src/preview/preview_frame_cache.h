#pragma once

#include "preview_animation.h"

#include <QHash>

#include <list>

// ============================
// Types
// ============================

// LRU cache of decoded animations, evicted by total frame bytes.
class PreviewFrameCache {
  public:
    explicit PreviewFrameCache(qint64 budgetBytes);

    DecodedAnimationPtr find(const QString &key);
    void insert(const QString &key, DecodedAnimationPtr animation);

    qint64 bytes() const;
    int count() const;

  private:
    struct Entry {
        QString key;
        DecodedAnimationPtr animation;
        qint64 bytes = 0;
    };

    void evictToBudget();

    qint64 m_budgetBytes;
    qint64 m_bytes = 0;
    std::list<Entry> m_order;
    QHash<QString, std::list<Entry>::iterator> m_index;
};
