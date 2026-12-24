#pragma once

#include <QAbstractListModel>
#include <QHash>
#include <QJsonValue>
#include <QList>
#include <QSortFilterProxyModel>
#include <QString>
#include <QUrl>

class BackendClient;

inline constexpr int kLogMaxLinesPerSource = 5000;

enum class LogSource { Backend, Frontend, Wallpaper };

struct LogEntry {
    LogSource source = LogSource::Backend;
    QString raw;
    QString timestamp;
    QString timeOnly;
    QString dateOnly;
    QString category;
    QString level;
    QString message;
};

class LogModel : public QAbstractListModel {
    Q_OBJECT
    Q_PROPERTY(int backendCount READ backendCount NOTIFY countsChanged)
    Q_PROPERTY(int frontendCount READ frontendCount NOTIFY countsChanged)
    Q_PROPERTY(int wallpaperCount READ wallpaperCount NOTIFY countsChanged)

  public:
    enum Role {
        SourceRole = Qt::UserRole + 1,
        RawRole,
        TimestampRole,
        TimeOnlyRole,
        DateOnlyRole,
        PrefixRole,
        CategoryRole,
        LevelRole,
        MessageRole,
    };

    explicit LogModel(BackendClient *client = nullptr, QObject *parent = nullptr);

    int rowCount(const QModelIndex &parent = QModelIndex()) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    int backendCount() const;
    int frontendCount() const;
    int wallpaperCount() const;
    int countFor(LogSource source) const;
    const LogEntry &entryAt(int row) const;

    static QString sourceName(LogSource source);

    void appendText(LogSource source, const QString &text, const QString &category = {}, const QString &level = {});

    Q_INVOKABLE void clearAll();

  signals:
    void countsChanged();

  private:
    void handleEvent(const QString &method, const QJsonValue &params);
    void handleBackendLog(const QString &type, const QString &category, const QString &level, const QString &message);
    void appendEntry(const LogEntry &entry);
    void removeOldest(LogSource source);
    void setCount(LogSource source, int count);
    void installFrontendSink();

    QList<LogEntry> m_entries;
    int m_counts[3] = {0, 0, 0};
};

class LogFilterModel : public QSortFilterProxyModel {
    Q_OBJECT
    Q_PROPERTY(int count READ count NOTIFY countChanged)
    Q_PROPERTY(int backendCount READ backendCount NOTIFY countsChanged)
    Q_PROPERTY(int frontendCount READ frontendCount NOTIFY countsChanged)
    Q_PROPERTY(int wallpaperCount READ wallpaperCount NOTIFY countsChanged)
    Q_PROPERTY(bool showBackend READ showBackend WRITE setShowBackend NOTIFY filtersChanged)
    Q_PROPERTY(bool showFrontend READ showFrontend WRITE setShowFrontend NOTIFY filtersChanged)
    Q_PROPERTY(bool showWallpaper READ showWallpaper WRITE setShowWallpaper NOTIFY filtersChanged)
    Q_PROPERTY(QString levelFilter READ levelFilter WRITE setLevelFilter NOTIFY filtersChanged)
    Q_PROPERTY(QString searchText READ searchText WRITE setSearchText NOTIFY filtersChanged)
    Q_PROPERTY(bool wrapText READ wrapText WRITE setWrapText NOTIFY wrapTextChanged)

  public:
    explicit LogFilterModel(LogModel *store, QObject *parent = nullptr);

    int count() const;
    int backendCount() const;
    int frontendCount() const;
    int wallpaperCount() const;

    bool showBackend() const { return m_showBackend; }
    bool showFrontend() const { return m_showFrontend; }
    bool showWallpaper() const { return m_showWallpaper; }
    QString levelFilter() const { return m_levelFilter; }
    QString searchText() const { return m_searchText; }
    bool wrapText() const { return m_wrapText; }

    void setShowBackend(bool shown);
    void setShowFrontend(bool shown);
    void setShowWallpaper(bool shown);
    void setLevelFilter(const QString &level);
    void setSearchText(const QString &text);
    void setWrapText(bool wrap);

    bool filterAcceptsRow(int sourceRow, const QModelIndex &sourceParent) const override;

    Q_INVOKABLE void clearAll();
    Q_INVOKABLE void copyFiltered() const;
    Q_INVOKABLE void copyText(const QString &text) const;
    Q_INVOKABLE bool exportFiltered(const QUrl &file) const;
    Q_INVOKABLE QString selectedText(int startRow, int startPos, int endRow, int endPos) const;

  signals:
    void countChanged();
    void countsChanged();
    void filtersChanged();
    void wrapTextChanged();

  private:
    void refilter();
    bool sourceShown(LogSource source) const;
    QString filteredText() const;

    LogModel *m_store;
    bool m_showBackend = true;
    bool m_showFrontend = true;
    bool m_showWallpaper = true;
    QString m_levelFilter = QStringLiteral("all");
    QString m_searchText;
    bool m_wrapText = true;
};
