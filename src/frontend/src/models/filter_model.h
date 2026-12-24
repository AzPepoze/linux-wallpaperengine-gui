#pragma once

#include "wallpaper_model.h"

#include <QHash>
#include <QSet>
#include <QSortFilterProxyModel>
#include <QString>
#include <QStringList>
#include <QVariantMap>

class BackendClient;

class FilterModel : public QSortFilterProxyModel {
    Q_OBJECT
    Q_PROPERTY(int count READ count NOTIFY countChanged)
    Q_PROPERTY(QString searchText READ searchText WRITE setSearchText NOTIFY searchTextChanged)
    Q_PROPERTY(QString sortMethod READ sortMethod WRITE setSortMethod NOTIFY sortMethodChanged)
    Q_PROPERTY(QVariantMap filters READ filters NOTIFY filtersChanged)
    Q_PROPERTY(QVariantMap defaults READ defaults CONSTANT)

  public:
    enum class Scope { Installed, Workshop };

    explicit FilterModel(BackendClient *client, Scope scope = Scope::Installed, QObject *parent = nullptr);

    int count() const;
    QString searchText() const;
    void setSearchText(const QString &text);
    QString sortMethod() const;
    void setSortMethod(const QString &method);
    QVariantMap filters() const;
    QVariantMap defaults() const;

    void setSourceModel(QAbstractItemModel *model) override;

    Q_INVOKABLE void load();
    Q_INVOKABLE void save();
    Q_INVOKABLE void toggleTag(const QString &key, const QString &item);
    Q_INVOKABLE void setTags(const QString &key, const QStringList &items, bool state);
    Q_INVOKABLE void reset();
    Q_INVOKABLE void setSubscribedIds(const QStringList &ids);
    Q_INVOKABLE void clearSubscribedIds();
    Q_INVOKABLE void removeSubscribedId(const QString &id);

  signals:
    void countChanged();
    void searchTextChanged();
    void sortMethodChanged();
    void filtersChanged();
    void loaded();

  protected:
    bool filterAcceptsRow(int sourceRow, const QModelIndex &sourceParent) const override;
    bool lessThan(const QModelIndex &left, const QModelIndex &right) const override;

  private:
    void setFilters(const QVariantMap &filters);
    void rebuildActiveTags();
    bool matchesFilters(const WallpaperItem &item) const;
    bool matchesSearch(const WallpaperItem &item) const;
    const WallpaperItem *itemFor(const QModelIndex &sourceIndex) const;

    BackendClient *m_client;
    Scope m_scope;
    QString m_getMethod;
    QString m_saveMethod;
    QVariantMap m_defaults;
    QVariantMap m_filters;
    QHash<QString, QStringList> m_activeTags;
    QString m_searchText;
    QString m_sortMethod;
    QSet<QString> m_subscribedIds;
    bool m_subscribedLoaded = false;
};
