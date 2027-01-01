# BytesBilled

BytesBilled is a BigQuery cost audit that runs in your browser. You run one read-only query in the BigQuery console, copy the results (or save them as a CSV file), and paste them on the page. The page then shows:

- your query spend at a 30-day rate, by source (dbt, Looker Studio, scheduled queries, service accounts and so on) and by person or service account;
- cost drivers: one row per query pattern, ranked by cost, each with a likely cause, a fix and an estimated saving;
- an on-demand versus Editions check;
- a storage billing check: logical versus physical storage cost for each dataset, with the statement to change it.

**App:** https://priyeshrk003.github.io/bytesbilled/

## Nothing is uploaded

The page reads your results in your own browser tab. It has no backend and sends no data anywhere. After the fonts were moved onto this site, the page makes no requests to outside hosts. You can check this yourself in your browser's developer tools, on the Network tab.

## What the queries read

Both queries are read-only `SELECT` statements against BigQuery's `INFORMATION_SCHEMA` metadata views.

| Query | Reads | Never reads |
| --- | --- | --- |
| [`sql/compute.sql`](sql/compute.sql) | Job metadata: which queries ran, who ran them, bytes billed, slot time, labels and the query text of past jobs | The rows in your tables |
| [`sql/storage.sql`](sql/storage.sql) | Table sizes per dataset, and each dataset's storage billing model | The rows in your tables |

The same two queries are built into `index.html`, and the page fills in your region and look-back period when you copy them from there. [`scripts/check_sql_sync.py`](scripts/check_sql_sync.py) checks that the files in `sql/` still match the page, and a GitHub Actions workflow runs that check on every push.

**Not yet tested live.** The queries have not yet been tested against a live BigQuery project. They were only checked for syntax.

## Roles you need

- Compute export: **BigQuery Resource Viewer** (`roles/bigquery.resourceViewer`) on the project. This lets you see the project's job history.
- Storage export: **BigQuery Metadata Viewer** (`roles/bigquery.metadataViewer`) on the project.

## How to run an export

1. On the [app page](https://priyeshrk003.github.io/bytesbilled/), click **Copy query and open BigQuery**. It uses the `us` region and the last 30 days; click **Change** first if your data is elsewhere.
2. Pick your project, paste the query into a new query tab and click **Run**.
3. Click **Save results** and copy the results to the clipboard. If there is no copy option, download the CSV instead.
4. Go back to the page and press Ctrl+V or ⌘V, or press **Paste my results**. For a CSV, press **Choose a CSV file** or drop it on the page.

If the results are too big for the clipboard, download the CSV and drop the file on the page. For the optional storage check, pick **Storage export** on the page and repeat the steps.

You can also take the queries from [`sql/`](sql/). Replace `{{REGION}}` (for example `us` or `eu`) and, in the compute query, `{{DAYS}}` (for example `30`).

The compute query returns the 500 most expensive query patterns, which keeps the results small enough to copy. Totals still cover every job.

Running the queries usually costs a few cents.

## What's in this repo

| Path | What it is |
| --- | --- |
| `index.html` | The whole app: one HTML file, no build step |
| `fonts/` | Martian Mono and Schibsted Grotesk, served from this site, with their SIL Open Font License texts |
| `sql/compute.sql`, `sql/storage.sql` | The two export queries, copied from the page |
| `scripts/check_sql_sync.py` | Fails if the `sql/` files drift from the queries in `index.html` |
| `.github/workflows/sql-sync.yml` | Runs the sync check on push and pull requests |
| `.nojekyll` | Tells GitHub Pages to serve the files as they are |
| `assets/cover.png` | The image used for link previews and the store listing |

## Unlock links

A link such as `https://priyeshrk003.github.io/bytesbilled/#unlock=CODE` unlocks the full report in that browser, including in a tab that is already open. The part after `#` is not sent to the server, and the page removes it from the address bar.

## Publishing changes

The site is served by GitHub Pages from the `gh-pages` branch. After a change lands on `main`, publish it with:

```
git push origin main:gh-pages
```

To publish straight from `main` instead, open the repository's Settings, then Pages, and set the branch to `main`.

## Trademark

BytesBilled is independent and is not affiliated with or endorsed by Google. BigQuery is a trademark of Google LLC.
