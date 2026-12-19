use serde::Deserialize;
use serde_json::Value;

#[derive(Debug, Clone, Deserialize)]
pub struct SceneNode {
    pub id: String,
    pub kind: String,
    #[serde(default)]
    pub props: SceneProps,
    #[serde(default)]
    pub children: Vec<SceneNode>,
    #[serde(default)]
    pub mods: Vec<SceneMod>,
}

#[derive(Debug, Clone, Default, Deserialize)]
#[serde(default)]
pub struct SceneProps {
    pub text: Option<String>,
    pub view: Option<String>,
    pub font: Option<String>,
    pub font_size: Option<f64>,
    #[serde(rename = "fontSize")]
    pub font_size_camel: Option<f64>,
    pub font_weight: Option<f64>,
    #[serde(rename = "fontWeight")]
    pub font_weight_camel: Option<f64>,
    pub color: Option<Rgba>,
    pub fill: Option<Rgba>,
    pub bar: Option<Rgba>,
    pub tint: Option<Rgba>,
    pub alignment: Option<String>,
    pub spacing: Option<f64>,
    pub placeholder: Option<String>,
    #[serde(rename = "isOn")]
    pub is_on: Option<bool>,
    pub value: Option<f64>,
    pub total: Option<f64>,
    pub title: Option<String>,
    #[serde(rename = "navTitle")]
    pub nav_title: Option<String>,
    #[serde(rename = "backVisible")]
    pub back_visible: Option<bool>,
    pub selection: Option<String>,
    pub options: Vec<SceneOption>,
    #[serde(rename = "systemName")]
    pub system_name: Option<String>,
    pub name: Option<String>,
    pub shape: Option<String>,
    #[serde(rename = "cornerRadius")]
    pub corner_radius: Option<f64>,
    #[serde(rename = "buttonStyle")]
    pub button_style: Option<String>,
    #[serde(rename = "pickerStyle")]
    pub picker_style: Option<String>,
    pub disabled: Option<bool>,
    pub hidden: Option<bool>,
    pub tag: Option<String>,
    #[serde(rename = "typeName")]
    pub type_name: Option<String>,
    pub columns: Option<i64>,
    pub action: Option<String>,
    pub header: Option<String>,
    pub footer: Option<String>,
    #[serde(rename = "lineLimit")]
    pub line_limit: Option<i64>,
    #[serde(rename = "monospacedDigit")]
    pub monospaced_digit: Option<bool>,
    pub markers: Vec<String>,
    #[serde(rename = "minValue")]
    pub min_value: Option<f64>,
    #[serde(rename = "maxValue")]
    pub max_value: Option<f64>,
    pub step: Option<f64>,
    pub secure: Option<bool>,
    pub role: Option<String>,
    pub style: Option<String>,
    pub expanded: Option<bool>,
    pub url: Option<String>,
    pub gradient: Option<String>,
    pub material: Option<String>,
    pub selected: Option<String>,
    pub tabs: Vec<SceneOption>,
}

#[derive(Debug, Clone, Deserialize)]
pub struct SceneOption {
    pub tag: String,
    #[serde(default)]
    pub label: String,
}

#[derive(Debug, Clone, Default, Deserialize)]
#[serde(default)]
pub struct SceneMod {
    #[serde(rename = "type")]
    pub kind: String,
    #[serde(default)]
    pub edges: Vec<String>,
    pub amount: Option<f64>,
    pub width: Option<f64>,
    pub height: Option<f64>,
    #[serde(rename = "minWidth")]
    pub min_width: Option<f64>,
    #[serde(rename = "maxWidth")]
    pub max_width: Option<f64>,
    #[serde(rename = "minHeight")]
    pub min_height: Option<f64>,
    #[serde(rename = "maxHeight")]
    pub max_height: Option<f64>,
    pub alignment: Option<String>,
    pub color: Option<Rgba>,
    pub radius: Option<f64>,
    pub opacity: Option<f64>,
    pub x: Option<f64>,
    pub y: Option<f64>,
    pub blur: Option<f64>,
    pub shape: Option<String>,
    pub node: Option<Box<SceneNode>>,
    pub hidden: Option<bool>,
    pub title: Option<String>,
    pub label: Option<String>,
    pub scale: Option<f64>,
    pub angle: Option<f64>,
}

#[derive(Debug, Clone, Copy, Deserialize, PartialEq)]
pub struct Rgba {
    pub r: f64,
    pub g: f64,
    pub b: f64,
    pub a: f64,
}

impl SceneProps {
    pub fn font_size(&self) -> f32 {
        self.font_size.or(self.font_size_camel).unwrap_or(17.0) as f32
    }

    pub fn font_weight(&self) -> f32 {
        self.font_weight.or(self.font_weight_camel).unwrap_or(400.0) as f32
    }
}

pub fn parse_scene(text: &str) -> Result<SceneNode, String> {
    let value: Value = serde_json::from_str(text).map_err(|err| err.to_string())?;
    if let Some(kind) = value.get("kind").and_then(|k| k.as_str()) {
        if kind == "error" {
            let message = value
                .pointer("/props/text")
                .and_then(|v| v.as_str())
                .unwrap_or("guest error");
            return Err(message.to_string());
        }
    }
    serde_json::from_value(value).map_err(|err| err.to_string())
}
