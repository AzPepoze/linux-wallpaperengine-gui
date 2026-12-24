#include "SteamQueryRunner.h"

#include "SteamLogging.h"

#include <memory>
#include <span>

namespace lwpe_gui::steam {

// ============================
// Helpers
// ============================

namespace {

    struct Attempt {
        quint32 queryType = 0;
        quint32 itemType = 0;
    };

    QList<quint32> withFallbacks(quint32 requested, std::span<const quint32> fallbacks)
    {
        QList<quint32> values {requested};
        for (const quint32 value : fallbacks) {
            if (!values.contains(value)) {
                values.append(value);
            }
        }
        return values;
    }

    QList<Attempt> planAttempts(const SteamQueryOptions& options)
    {
        QList<Attempt> plan;
        for (const quint32 queryType : withFallbacks(options.queryType, kFallbackQueryTypes)) {
            for (const quint32 itemType : withFallbacks(options.itemType, kFallbackItemTypes)) {
                plan.append(Attempt {queryType, itemType});
            }
        }
        return plan;
    }

    // ============================
    // Main logic
    // ============================

    class QueryJob : public std::enable_shared_from_this<QueryJob>
    {
    public:
        QueryJob(SteamAdapter& adapter, SteamQueryOptions options, QueryDone done)
            : m_adapter(adapter),
              m_options(std::move(options)),
              m_done(std::move(done)),
              m_attempts(planAttempts(m_options)),
              m_bestQueryType(m_options.queryType),
              m_bestItemType(m_options.itemType)
        {
        }

        void start() { tryNextAttempt(); }

    private:
        SteamQuery queryFor(int page, quint32 queryType, quint32 itemType) const
        {
            return SteamQuery {page, queryType, itemType, m_options.filter, {}};
        }

        void tryNextAttempt()
        {
            if (m_nextAttempt >= m_attempts.size()) {
                finish();
                return;
            }
            const Attempt attempt = m_attempts.at(m_nextAttempt++);
            const auto self = shared_from_this();
            m_adapter.getAllItems(
                queryFor(m_options.startingSteamPage(), attempt.queryType, attempt.itemType),
                [self, attempt](SteamResult<SteamPage> result) { self->onAttemptDone(attempt, std::move(result)); });
        }

        void onAttemptDone(Attempt attempt, SteamResult<SteamPage> result)
        {
            if (!result.ok()) {
                qCWarning(lcSteam) << "getAllItems failed" << attempt.queryType << attempt.itemType << result.error;
                m_lastError = result.error;
                tryNextAttempt();
                return;
            }
            m_anyOk = true;
            const SteamPage& page = result.value;
            m_totalResults = page.totalResults;
            m_nextCursor = page.nextCursor;
            if (page.items.isEmpty()) {
                tryNextAttempt();
                return;
            }
            m_bestQueryType = attempt.queryType;
            m_bestItemType = attempt.itemType;
            m_items = page.items;
            m_nextExtraPage = 1;
            fetchNextExtraPage();
        }

        void fetchNextExtraPage()
        {
            if (m_nextExtraPage >= m_options.steamPagesPerPage()) {
                finish();
                return;
            }
            if (m_totalResults > 0 && static_cast<quint64>(m_items.size()) >= m_totalResults) {
                finish();
                return;
            }
            const int page = m_options.startingSteamPage() + m_nextExtraPage;
            ++m_nextExtraPage;
            const auto self = shared_from_this();
            m_adapter.getAllItems(
                queryFor(page, m_bestQueryType, m_bestItemType),
                [self, page](SteamResult<SteamPage> result) { self->onExtraPageDone(page, std::move(result)); });
        }

        void onExtraPageDone(int page, SteamResult<SteamPage> result)
        {
            if (result.ok()) {
                m_items.append(result.value.items);
            } else {
                qCWarning(lcSteam) << "Multi-page fetch failed for Steam page" << page << result.error;
            }
            fetchNextExtraPage();
        }

        void finish()
        {
            if (m_items.size() > m_options.pageSize) {
                m_items.resize(m_options.pageSize);
            }
            if (m_items.isEmpty() && !m_anyOk && !m_lastError.isEmpty()) {
                m_done(failedResult<SteamPage>(m_lastError));
                return;
            }
            m_done(okResult(SteamPage {m_items, m_totalResults, m_nextCursor}));
        }

        SteamAdapter& m_adapter;
        SteamQueryOptions m_options;
        QueryDone m_done;
        QList<Attempt> m_attempts;
        qsizetype m_nextAttempt = 0;
        quint32 m_bestQueryType;
        quint32 m_bestItemType;
        quint64 m_totalResults = 0;
        int m_nextExtraPage = 1;
        QList<SteamItem> m_items;
        QString m_lastError;
        QString m_nextCursor;
        bool m_anyOk = false;
    };

} // namespace

void runSteamQuery(SteamAdapter& adapter, const SteamQueryOptions& options, QueryDone done)
{
    auto job = std::make_shared<QueryJob>(adapter, options, std::move(done));
    job->start();
}

} // namespace lwpe_gui::steam
