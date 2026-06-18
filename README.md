# PRISM

**Performance Review & Intelligence System for Marketing**

PRISM is a Ruby on Rails application that analyzes Google Ads accounts and returns actionable recommendations to improve campaign performance. It combines ad platform data with HubSpot attribution to connect ad spend to real subscription outcomes.

## What it analyzes

| Layer | Data source | What PRISM checks |
|-------|-------------|-------------------|
| **Campaigns** | Google Ads API | Spend, CPA, CTR, budget constraints, wasted search terms, ad copy |
| **Landing pages** | Google Ads API + crawl | Speed score, mobile-friendliness, CTAs, meta tags, conversion rate |
| **Competitive landscape** | Google Ads auction insights | Impression share, rank loss, budget loss, market position |
| **Company context** | Your website | Messaging alignment, trust signals, pricing CTAs |
| **Attribution** | HubSpot CRM | Lead → subscription conversion, tenure, LTV by campaign |

Facebook Ads support is planned for a future release.

## Architecture

```
app/services/prism/
├── google_ads/          # GAQL queries + campaign data fetcher
├── hubspot/             # Lead/subscription attribution
├── analyzers/           # Campaign, landing page, competitive, company
├── engine/              # Orchestrator + recommendation engine
└── facebook_ads/        # Placeholder for Phase 2
```

## Setup

### Prerequisites

- Ruby 3.3+
- PostgreSQL
- Redis (for Sidekiq background jobs)
- Google Ads API credentials ([setup guide](https://developers.google.com/google-ads/api/docs/first-call/overview))
- HubSpot private app token with CRM read access

### Install

```bash
cd ~/code/ads_analyzer
cp .env.example .env
# Edit .env with your credentials

bundle install
bin/rails db:create db:migrate
```

### Environment variables

See `.env.example` for the full list. Key variables:

```
GOOGLE_ADS_DEVELOPER_TOKEN=
GOOGLE_ADS_CLIENT_ID=
GOOGLE_ADS_CLIENT_SECRET=
GOOGLE_ADS_REFRESH_TOKEN=
GOOGLE_ADS_CUSTOMER_ID=
HUBSPOT_ACCESS_TOKEN=
COMPANY_WEBSITE=https://yoursite.com
```

Adjust HubSpot property names in `.env` to match your portal's custom fields for subscription tracking.

### Google Ads OAuth (refresh token)

1. In [Google Cloud Console](https://console.cloud.google.com/):
   - Enable the **Google Ads API**
   - Configure the **OAuth consent screen** and add scope `https://www.googleapis.com/auth/adwords`
   - Create an OAuth client (**Desktop app** recommended) and copy the client ID and secret into `.env`
2. Generate a refresh token:

```bash
bin/rails prism:google_ads_auth
```

3. Paste the printed `GOOGLE_ADS_REFRESH_TOKEN` into `.env`, then verify:

```bash
bin/rails prism:verify_google_ads
```

If you use a **Web application** OAuth client instead, add `http://127.0.0.1:8080/` to **Authorized redirect URIs** (or set `GOOGLE_ADS_OAUTH_PORT` to match your port).

## Usage

### Web dashboard

```bash
bin/rails server
# Visit http://localhost:3000
```

### CLI (synchronous)

```bash
bin/rails prism:analyze
```

### Background job (via UI)

Click "Run New Analysis" — the job runs via Sidekiq:

```bash
bundle exec sidekiq
```

## Output

Each analysis produces an `AnalysisReport` with:

- Raw campaign, landing page, competitive, company, and HubSpot data
- Prioritized `Recommendation` records across categories: budget, keywords, ad copy, landing page, competitive, attribution, structure
- A summary with spend, conversions, lead-to-subscription rate, and top actions

## Roadmap

- [x] Google Ads campaign analysis
- [x] Landing page crawl + analysis
- [x] Competitive impression share analysis
- [x] HubSpot lead → subscription attribution
- [x] Recommendation engine
- [ ] Facebook Ads integration
- [ ] Scheduled recurring analyses
- [ ] Export to PDF/CSV
- [ ] AI-powered ad copy suggestions

## Codename

**PRISM** — because it refracts raw advertising data across multiple dimensions (ads, landing pages, competition, CRM) into a clear spectrum of optimization actions.
