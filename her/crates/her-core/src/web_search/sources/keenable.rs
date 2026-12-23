//! Keenable (https://docs.keenable.ai/api-reference/search). Semantic web search
//! returning ranked results with markdown snippets.

use async_trait::async_trait;
use her_protocol::web_search::WebSearchNeeds;
use serde_json::Value;
use serde_json::json;

use super::Adapter;
use super::Found;
use super::Net;
use super::SearchError;
use super::SearchRequest;
use super::Spec;
use super::json_answer;
use super::opt_text;
use super::text_of;
use crate::web_search::pipeline::MAX_RESULTS;
use crate::web_search::pipeline::RawHit;

pub(super) struct Keenable;

static SPEC: Spec = Spec {
    id: "keenable",
    name: "Keenable",
    needs: WebSearchNeeds::Key,
    env: Some("KEENABLE_API_KEY"),
    key_url: Some("https://app.keenable.ai/console/api-keys"),
    endpoint: "https://api.keenable.ai",
};

const SNIPPET_MAX_LENGTH: usize = 2000;

fn body(request: &SearchRequest) -> Value {
    let mut query = request.query.clone();
    let mut site: Option<&str> = None;
    if request.allowed.len() == 1 {
        site = Some(request.allowed[0].as_str());
    } else if request.allowed.len() > 1 {
        for domain in &request.allowed {
            query.push_str(" site:");
            query.push_str(domain);
        }
    }

    let mut body = json!({
        "query": query,
        "max_results": MAX_RESULTS,
        "disable_cards": true,
        "snippet_max_length": SNIPPET_MAX_LENGTH,
    });
    if let Some(s) = site {
        body["site"] = json!(s);
    }
    if !request.blocked.is_empty() {
        body["exclude_domains"] = json!(request.blocked);
    }
    if let Some(since) = request.since {
        body["published_after"] = json!(since.format("%Y-%m-%d").to_string());
    }
    body
}

fn parse(answer: &Value) -> Result<Vec<RawHit>, SearchError> {
    let results = answer
        .get("results")
        .and_then(Value::as_array)
        .ok_or_else(|| SearchError::BadResponse("no results".into()))?;
    Ok(results
        .iter()
        .map(|result| RawHit {
            title: text_of(result, "title"),
            url: text_of(result, "url"),
            date: opt_text(result, "published_at"),
            passages: opt_text(result, "snippet").into_iter().collect(),
        })
        .collect())
}

#[async_trait]
impl Adapter for Keenable {
    fn spec(&self) -> &'static Spec {
        &SPEC
    }

    async fn search(&self, request: &SearchRequest, net: &Net) -> Result<Found, SearchError> {
        let call = net
            .http
            .post(format!("{}/v1/search", net.endpoint))
            .bearer_auth(net.key.as_deref().unwrap_or_default())
            .json(&body(request));
        Ok(Found {
            hits: parse(&json_answer(call).await?)?,
            recency_applied: request.since.is_some(),
        })
    }
}

#[cfg(test)]
mod tests {
    use chrono::NaiveDate;

    use super::*;

    #[test]
    fn filters_go_as_keenable_names_them() {
        let request = SearchRequest {
            query: "rust async".into(),
            allowed: vec!["docs.rs".into()],
            blocked: vec!["pinterest.com".into()],
            since: NaiveDate::from_ymd_opt(2026, 12, 16),
            ..SearchRequest::default()
        };
        let b = body(&request);
        assert_eq!(b["query"], "rust async");
        assert_eq!(b["site"], "docs.rs");
        assert_eq!(b["exclude_domains"], json!(["pinterest.com"]));
        assert_eq!(b["published_after"], "2026-12-16");
        assert_eq!(b["disable_cards"], true);
        assert_eq!(b["snippet_max_length"], SNIPPET_MAX_LENGTH);
    }

    #[test]
    fn multiple_allowed_domains_use_site_operators() {
        let request = SearchRequest {
            query: "rust".into(),
            allowed: vec!["rust-lang.org".into(), "docs.rs".into()],
            ..SearchRequest::default()
        };
        let b = body(&request);
        assert_eq!(b["query"], "rust site:rust-lang.org site:docs.rs");
        assert!(b.get("site").is_none());
    }

    #[test]
    fn its_answer_parses_snippet() {
        let hits = parse(&json!({
            "query": "q",
            "mode": "pro",
            "results": [{
                "title": "t",
                "url": "https://a.test",
                "snippet": "markdown snippet",
                "published_at": "2026-10-30T00:00:00Z"
            }]
        }))
        .unwrap();
        assert_eq!(hits[0].passages, ["markdown snippet"]);
        assert_eq!(hits[0].date.as_deref(), Some("2026-10-30T00:00:00Z"));
        assert!(matches!(
            parse(&json!({"error": "bad"})),
            Err(SearchError::BadResponse(_))
        ));
    }
}
