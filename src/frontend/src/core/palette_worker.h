#pragma once

#include "color_math.h"

#include <QFuture>
#include <QList>
#include <QObject>
#include <QUrl>

// Decodes an image and extracts its palette on a worker thread. Only the newest request delivers a result.
class PaletteWorker : public QObject {
    Q_OBJECT

  public:
    explicit PaletteWorker(QObject *parent = nullptr);

    void request(const QUrl &url);
    void cancel();

  signals:
    void ready(QList<RgbColor> palette);

  private:
    QFuture<QList<RgbColor>> m_future;
    quint64 m_generation = 0;
};
