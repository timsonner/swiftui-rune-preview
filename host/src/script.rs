use serde::Deserialize;
use serde_json::{json, Value};

use crate::guest::GuestSession;
use crate::scene::SceneNode;

#[derive(Debug, Clone, Deserialize)]
pub struct Step {
    #[serde(rename = "type")]
    pub event: String,
    pub id: Option<String>,
    #[serde(default)]
    pub kind: Option<String>,
    pub label: Option<String>,
    pub text: Option<String>,
    pub value: Option<bool>,
    pub tag: Option<String>,
    #[serde(rename = "colorScheme")]
    pub color_scheme: Option<String>,
    #[serde(rename = "dynamicType")]
    pub dynamic_type: Option<String>,
}

#[derive(Debug, Clone)]
pub struct GuestEvent {
    pub kind: String,
    pub id: String,
    pub text: Option<String>,
    pub value: Option<bool>,
    pub tag: Option<String>,
    pub color_scheme: Option<String>,
    pub dynamic_type: Option<String>,
}

impl GuestEvent {
    pub fn to_json(&self) -> String {
        json!({
            "type": self.kind,
            "id": self.id,
            "text": self.text,
            "value": self.value,
            "tag": self.tag,
            "colorScheme": self.color_scheme,
            "dynamicType": self.dynamic_type,
        })
        .to_string()
    }
}

pub fn load_steps(text: &str) -> Result<Vec<Step>, String> {
    let value: Value = serde_json::from_str(text).map_err(|err| err.to_string())?;
    let steps = if let Some(events) = value.get("events") {
        serde_json::from_value(events.clone()).map_err(|err| err.to_string())?
    } else if value.is_array() {
        serde_json::from_value(value).map_err(|err| err.to_string())?
    } else {
        vec![serde_json::from_value(value).map_err(|err| err.to_string())?]
    };
    Ok(steps)
}

pub fn play(
    session: &mut GuestSession,
    scene: &mut SceneNode,
    raw: &mut String,
    path: &std::path::Path,
) -> Result<(), String> {
    let steps = load_script(path)?;
    for step in steps {
        let event = resolve(scene, &step)?;
        let (next, text) = session.event(&event.to_json())?;
        *scene = next;
        *raw = text;
    }
    Ok(())
}

pub fn load_script(path: &std::path::Path) -> Result<Vec<Step>, String> {
    let text = std::fs::read_to_string(path).map_err(|err| err.to_string())?;
    load_steps(&text)
}

pub fn resolve(scene: &SceneNode, step: &Step) -> Result<GuestEvent, String> {
    let kind = match step.event.as_str() {
        "type" => "setText".to_string(),
        other => other.to_string(),
    };
    if kind == "env" {
        return Ok(GuestEvent {
            kind,
            id: String::new(),
            text: None,
            value: None,
            tag: None,
            color_scheme: step.color_scheme.clone(),
            dynamic_type: step.dynamic_type.clone(),
        });
    }
    let id = if let Some(id) = step.id.clone().filter(|id| !id.is_empty()) {
        id
    } else {
        let node_kind = step
            .kind
            .clone()
            .or_else(|| default_node_kind(&kind))
            .ok_or_else(|| format!("step {kind} needs id, kind, or label"))?;
        let label = match_label(step, &kind);
        find_id(scene, &node_kind, label)
            .ok_or_else(|| format!("no {node_kind} matched {}", label.unwrap_or("(first)")))?
    };
    let text = match kind.as_str() {
        "setText" | "submit" | "setValue" => step.text.clone(),
        _ => None,
    };
    Ok(GuestEvent {
        kind,
        id,
        text,
        value: step.value,
        tag: step.tag.clone(),
        color_scheme: step.color_scheme.clone(),
        dynamic_type: step.dynamic_type.clone(),
    })
}

fn default_node_kind(event: &str) -> Option<String> {
    match event {
        "setText" | "submit" => Some("textfield".to_string()),
        "setValue" => Some("slider".to_string()),
        "navPop" => Some("navstack".to_string()),
        "dismissSheet" => Some("sheet".to_string()),
        _ => None,
    }
}

fn match_label<'a>(step: &'a Step, event: &str) -> Option<&'a str> {
    match event {
        "setText" | "submit" => step.label.as_deref(),
        _ => step.label.as_deref().or(step.text.as_deref()),
    }
}

fn find_id(node: &SceneNode, kind: &str, label: Option<&str>) -> Option<String> {
    if node.kind == kind && label_ok(node, label) {
        return Some(node.id.clone());
    }
    for child in &node.children {
        if let Some(id) = find_id(child, kind, label) {
            return Some(id);
        }
    }
    None
}

fn label_ok(node: &SceneNode, label: Option<&str>) -> bool {
    let Some(label) = label else {
        return true;
    };
    blob(node).contains(label)
}

fn blob(node: &SceneNode) -> String {
    let mut parts = Vec::new();
    collect(node, &mut parts);
    parts.join("\n")
}

fn collect(node: &SceneNode, parts: &mut Vec<String>) {
    if let Some(text) = &node.props.text {
        parts.push(text.clone());
    }
    if let Some(text) = &node.props.title {
        parts.push(text.clone());
    }
    if let Some(text) = &node.props.nav_title {
        parts.push(text.clone());
    }
    if let Some(text) = &node.props.placeholder {
        parts.push(text.clone());
    }
    for child in &node.children {
        collect(child, parts);
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::scene::parse_scene;

    #[test]
    fn resolves_button_field_and_nav() {
        let scene = parse_scene(
            r#"{"id":"root","kind":"navstack","props":{"navTitle":"ClearAir"},"children":[
                {"id":"field","kind":"textfield","props":{"text":"","placeholder":"Search"}},
                {"id":"link","kind":"navlink","props":{},"children":[{"id":"lt","kind":"text","props":{"text":"Harbor"}}]},
                {"id":"go","kind":"button","props":{},"children":[{"id":"bt","kind":"text","props":{"text":"Star"}}]}
            ]}"#,
        )
        .unwrap();
        let tap = resolve(
            &scene,
            &Step {
                event: "tap".into(),
                id: None,
                kind: Some("button".into()),
                label: Some("Star".into()),
                text: None,
                value: None,
                tag: None,
                color_scheme: None,
                dynamic_type: None,
            },
        )
        .unwrap();
        assert_eq!(tap.id, "go");
        let typed = resolve(
            &scene,
            &Step {
                event: "setText".into(),
                id: None,
                kind: Some("textfield".into()),
                label: None,
                text: Some("nampa".into()),
                value: None,
                tag: None,
                color_scheme: None,
                dynamic_type: None,
            },
        )
        .unwrap();
        assert_eq!(typed.id, "field");
        assert_eq!(typed.text.as_deref(), Some("nampa"));
        let pop = resolve(
            &scene,
            &Step {
                event: "navPop".into(),
                id: None,
                kind: None,
                label: None,
                text: None,
                value: None,
                tag: None,
                color_scheme: None,
                dynamic_type: None,
            },
        )
        .unwrap();
        assert_eq!(pop.id, "root");
    }
}
