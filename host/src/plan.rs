use crate::scene::{Rgba, SceneMod, SceneNode};

#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Paint {
    pub r: f32,
    pub g: f32,
    pub b: f32,
    pub a: f32,
}

impl Paint {
    pub fn from_rgba(color: Rgba) -> Self {
        Self {
            r: color.r as f32,
            g: color.g as f32,
            b: color.b as f32,
            a: color.a as f32,
        }
    }
}

#[derive(Clone, Debug, PartialEq)]
pub struct Mod {
    pub kind: String,
    pub amount: Option<f32>,
    pub edges: Vec<String>,
    pub width: Option<f32>,
    pub height: Option<f32>,
    pub min_width: Option<f32>,
    pub max_width: Option<f32>,
    pub min_height: Option<f32>,
    pub max_height: Option<f32>,
    pub color: Option<Paint>,
    pub radius: Option<f32>,
    pub opacity: Option<f32>,
    pub x: Option<f32>,
    pub y: Option<f32>,
    pub blur: Option<f32>,
    pub label: Option<String>,
}

#[derive(Clone, Debug, PartialEq)]
pub enum Plan {
    Empty,
    Col {
        gap: f32,
        align: String,
        children: Vec<Plan>,
        mods: Vec<Mod>,
    },
    Row {
        gap: f32,
        align: String,
        children: Vec<Plan>,
        mods: Vec<Mod>,
    },
    Z {
        children: Vec<Plan>,
        mods: Vec<Mod>,
    },
    Text {
        text: String,
        size: f32,
        weight: f32,
        color: Paint,
        align: String,
        max_lines: Option<u32>,
        wrap: bool,
        mono: bool,
        mods: Vec<Mod>,
    },
    Button {
        id: String,
        style: String,
        tint: Paint,
        children: Vec<Plan>,
        mods: Vec<Mod>,
    },
    Scroll {
        kind: String,
        children: Vec<Plan>,
        mods: Vec<Mod>,
    },
    Section {
        header: String,
        children: Vec<Plan>,
        mods: Vec<Mod>,
    },
    Nav {
        id: String,
        title: String,
        back: bool,
        fill: Option<Paint>,
        bar: Option<Paint>,
        title_color: Option<Paint>,
        children: Vec<Plan>,
        mods: Vec<Mod>,
    },
    Field {
        id: String,
        text: String,
        placeholder: String,
        color: Option<Paint>,
        mods: Vec<Mod>,
    },
    Toggle {
        id: String,
        title: String,
        on: bool,
        tint: Paint,
        color: Option<Paint>,
        mods: Vec<Mod>,
    },
    Picker {
        id: String,
        style: String,
        selection: String,
        options: Vec<(String, String)>,
        mods: Vec<Mod>,
    },
    Progress {
        value: Option<f32>,
        total: f32,
        title: String,
        mods: Vec<Mod>,
    },
    Symbol {
        name: String,
        mods: Vec<Mod>,
    },
    Image {
        name: String,
        mods: Vec<Mod>,
    },
    Shape {
        shape: String,
        radius: f32,
        fill: Option<Paint>,
        mods: Vec<Mod>,
    },
    Spacer,
    Divider,
    Unsupported {
        name: String,
        children: Vec<Plan>,
    },
    Sheet {
        id: String,
        fill: Option<Paint>,
        children: Vec<Plan>,
    },
    Overlay {
        body: Box<Plan>,
        sheets: Vec<Plan>,
    },
    Slider {
        id: String,
        value: f32,
        min: f32,
        max: f32,
        tint: Paint,
        mods: Vec<Mod>,
    },
    Stepper {
        id: String,
        title: String,
        value: f32,
        mods: Vec<Mod>,
    },
    Gauge {
        title: String,
        value: f32,
        min: f32,
        max: f32,
        tint: Paint,
        mods: Vec<Mod>,
    },
    SecureField {
        id: String,
        text: String,
        placeholder: String,
        color: Option<Paint>,
        mods: Vec<Mod>,
    },
    TextEditor {
        id: String,
        text: String,
        color: Option<Paint>,
        mods: Vec<Mod>,
    },
    TabView {
        id: String,
        selected: String,
        tabs: Vec<(String, String)>,
        fill: Option<Paint>,
        bar: Option<Paint>,
        children: Vec<Plan>,
        mods: Vec<Mod>,
    },
    Menu {
        id: String,
        children: Vec<Plan>,
        mods: Vec<Mod>,
    },
    Link {
        title_children: Vec<Plan>,
        mods: Vec<Mod>,
    },
    Disclosure {
        id: String,
        title: String,
        expanded: bool,
        children: Vec<Plan>,
        mods: Vec<Mod>,
    },
    GroupBox {
        title: String,
        fill: Option<Paint>,
        children: Vec<Plan>,
        mods: Vec<Mod>,
    },
    Labeled {
        children: Vec<Plan>,
        mods: Vec<Mod>,
    },
    Unavailable {
        title: String,
        children: Vec<Plan>,
        mods: Vec<Mod>,
    },
    Gradient {
        kind: String,
        start: Option<Paint>,
        end: Option<Paint>,
        mods: Vec<Mod>,
    },
    DatePicker {
        title: String,
        text: String,
        color: Option<Paint>,
        mods: Vec<Mod>,
    },
    ColorPicker {
        title: String,
        fill: Option<Paint>,
        color: Option<Paint>,
        mods: Vec<Mod>,
    },
}

pub fn lower_root(node: &SceneNode) -> Plan {
    let sheets = collect_sheets(node);
    let parts = lower_list(node);
    let body = pack(parts);
    if sheets.is_empty() {
        body
    } else {
        Plan::Overlay {
            body: Box::new(body),
            sheets,
        }
    }
}

fn pack(mut parts: Vec<Plan>) -> Plan {
    if parts.len() == 1 {
        parts.pop().unwrap_or(Plan::Empty)
    } else if parts.is_empty() {
        Plan::Empty
    } else {
        Plan::Col {
            gap: 0.0,
            align: "center".to_string(),
            children: parts,
            mods: Vec::new(),
        }
    }
}

fn lower_list(node: &SceneNode) -> Vec<Plan> {
    match node.kind.as_str() {
        "group" | "foreach" | "empty" => node.children.iter().flat_map(lower_list).collect(),
        "sheet" | "alert" | "confirmationDialog" | "popover" | "cover" => Vec::new(),
        _ => vec![lower_one(node)],
    }
}

fn lower_one(node: &SceneNode) -> Plan {
    let mods = node.mods.iter().map(lower_mod).collect::<Vec<_>>();
    let children = node
        .children
        .iter()
        .flat_map(lower_list)
        .collect::<Vec<_>>();
    match node.kind.as_str() {
        "vstack" => Plan::Col {
            gap: node.props.spacing.unwrap_or(8.0) as f32,
            align: node
                .props
                .alignment
                .clone()
                .unwrap_or_else(|| "center".to_string()),
            children,
            mods,
        },
        "hstack" | "label" => Plan::Row {
            gap: node.props.spacing.unwrap_or(8.0) as f32,
            align: node
                .props
                .alignment
                .clone()
                .unwrap_or_else(|| "center".to_string()),
            children,
            mods,
        },
        "zstack" => Plan::Z { children, mods },
        "text" => Plan::Text {
            text: node.props.text.clone().unwrap_or_default(),
            size: node.props.font_size(),
            weight: node.props.font_weight(),
            color: node.props.color.map(Paint::from_rgba).unwrap_or(Paint {
                r: 0.0,
                g: 0.0,
                b: 0.0,
                a: 1.0,
            }),
            align: node
                .props
                .alignment
                .clone()
                .unwrap_or_else(|| "leading".to_string()),
            max_lines: node.props.line_limit.and_then(|n| u32::try_from(n).ok()),
            wrap: node.props.line_limit != Some(1),
            mono: node.props.monospaced_digit.unwrap_or(false),
            mods,
        },
        "button" | "navlink" => Plan::Button {
            id: node.id.clone(),
            style: node
                .props
                .button_style
                .clone()
                .unwrap_or_else(|| "automatic".to_string()),
            tint: node.props.tint.map(Paint::from_rgba).unwrap_or(Paint {
                r: 0.0,
                g: 0.478,
                b: 1.0,
                a: 1.0,
            }),
            children: if children.is_empty() {
                vec![Plan::Text {
                    text: node
                        .props
                        .text
                        .clone()
                        .unwrap_or_else(|| node.props.title.clone().unwrap_or_default()),
                    size: node.props.font_size(),
                    weight: 600.0,
                    color: node.props.color.map(Paint::from_rgba).unwrap_or(Paint {
                        r: 1.0,
                        g: 1.0,
                        b: 1.0,
                        a: 1.0,
                    }),
                    align: "center".to_string(),
                    max_lines: Some(1),
                    wrap: false,
                    mono: false,
                    mods: Vec::new(),
                }]
            } else {
                children
            },
            mods,
        },
        "toolbar" => Plan::Row {
            gap: 8.0,
            align: "center".to_string(),
            children,
            mods,
        },
        "lazyvgrid" => Plan::Col {
            gap: node.props.spacing.unwrap_or(8.0) as f32,
            align: "leading".to_string(),
            children,
            mods,
        },
        "scroll" | "list" | "form" => Plan::Scroll {
            kind: node.kind.clone(),
            children,
            mods,
        },
        "section" => Plan::Section {
            header: node.props.header.clone().unwrap_or_default(),
            children,
            mods,
        },
        "navstack" => Plan::Nav {
            id: node.id.clone(),
            title: node
                .props
                .nav_title
                .clone()
                .or(node.props.title.clone())
                .unwrap_or_default(),
            back: node.props.back_visible.unwrap_or(false),
            fill: node.props.fill.map(Paint::from_rgba),
            bar: node.props.bar.map(Paint::from_rgba),
            title_color: node.props.color.map(Paint::from_rgba),
            children,
            mods,
        },
        "textfield" => Plan::Field {
            id: node.id.clone(),
            text: node.props.text.clone().unwrap_or_default(),
            placeholder: node.props.placeholder.clone().unwrap_or_default(),
            color: node.props.color.map(Paint::from_rgba),
            mods,
        },
        "toggle" => Plan::Toggle {
            id: node.id.clone(),
            title: node
                .props
                .title
                .clone()
                .or(node.props.text.clone())
                .unwrap_or_default(),
            on: node.props.is_on.unwrap_or(false),
            tint: node.props.tint.map(Paint::from_rgba).unwrap_or(Paint {
                r: 0.0,
                g: 0.478,
                b: 1.0,
                a: 1.0,
            }),
            color: node.props.color.map(Paint::from_rgba),
            mods,
        },
        "picker" => Plan::Picker {
            id: node.id.clone(),
            style: node
                .props
                .picker_style
                .clone()
                .unwrap_or_else(|| "menu".to_string()),
            selection: node.props.selection.clone().unwrap_or_default(),
            options: node
                .props
                .options
                .iter()
                .map(|opt| {
                    (
                        opt.tag.clone(),
                        if opt.label.is_empty() {
                            opt.tag.clone()
                        } else {
                            opt.label.clone()
                        },
                    )
                })
                .collect(),
            mods,
        },
        "progress" => Plan::Progress {
            value: node.props.value.map(|v| v as f32),
            total: node.props.total.unwrap_or(1.0) as f32,
            title: node.props.title.clone().unwrap_or_default(),
            mods,
        },
        "symbol" => Plan::Symbol {
            name: node.props.system_name.clone().unwrap_or_default(),
            mods,
        },
        "image" => Plan::Image {
            name: node.props.name.clone().unwrap_or_default(),
            mods,
        },
        "shape" | "color" => Plan::Shape {
            shape: node
                .props
                .shape
                .clone()
                .unwrap_or_else(|| "rect".to_string()),
            radius: node.props.corner_radius.unwrap_or(0.0) as f32,
            fill: node.props.fill.or(node.props.color).map(Paint::from_rgba),
            mods,
        },
        "spacer" => Plan::Spacer,
        "divider" => Plan::Divider,
        "slider" => Plan::Slider {
            id: node.id.clone(),
            value: node.props.value.unwrap_or(0.0) as f32,
            min: node.props.min_value.unwrap_or(0.0) as f32,
            max: node.props.max_value.unwrap_or(1.0) as f32,
            tint: node.props.tint.map(Paint::from_rgba).unwrap_or(Paint {
                r: 0.0,
                g: 0.478,
                b: 1.0,
                a: 1.0,
            }),
            mods,
        },
        "stepper" => Plan::Stepper {
            id: node.id.clone(),
            title: node
                .props
                .title
                .clone()
                .or(node.props.text.clone())
                .unwrap_or_default(),
            value: node.props.value.unwrap_or(0.0) as f32,
            mods,
        },
        "gauge" => Plan::Gauge {
            title: node.props.title.clone().unwrap_or_default(),
            value: node.props.value.unwrap_or(0.0) as f32,
            min: node.props.min_value.unwrap_or(0.0) as f32,
            max: node.props.max_value.unwrap_or(1.0) as f32,
            tint: node.props.tint.map(Paint::from_rgba).unwrap_or(Paint {
                r: 0.0,
                g: 0.478,
                b: 1.0,
                a: 1.0,
            }),
            mods,
        },
        "secureField" => Plan::SecureField {
            id: node.id.clone(),
            text: node.props.text.clone().unwrap_or_default(),
            placeholder: node.props.placeholder.clone().unwrap_or_default(),
            color: node.props.color.map(Paint::from_rgba),
            mods,
        },
        "textEditor" => Plan::TextEditor {
            id: node.id.clone(),
            text: node.props.text.clone().unwrap_or_default(),
            color: node.props.color.map(Paint::from_rgba),
            mods,
        },
        "tabView" => Plan::TabView {
            id: node.id.clone(),
            selected: node.props.selected.clone().unwrap_or_default(),
            tabs: node
                .props
                .tabs
                .iter()
                .map(|tab| (tab.tag.clone(), tab.label.clone()))
                .collect(),
            fill: node.props.fill.map(Paint::from_rgba),
            bar: node.props.bar.map(Paint::from_rgba),
            children,
            mods,
        },
        "menu" => Plan::Menu {
            id: node.id.clone(),
            children,
            mods,
        },
        "link" => Plan::Link {
            title_children: children,
            mods,
        },
        "disclosureGroup" => Plan::Disclosure {
            id: node.id.clone(),
            title: node.props.title.clone().unwrap_or_default(),
            expanded: node.props.expanded.unwrap_or(false),
            children,
            mods,
        },
        "groupBox" => Plan::GroupBox {
            title: node.props.title.clone().unwrap_or_default(),
            fill: node.props.fill.map(Paint::from_rgba),
            children,
            mods,
        },
        "labeledContent" => Plan::Labeled { children, mods },
        "contentUnavailable" => Plan::Unavailable {
            title: node.props.title.clone().unwrap_or_default(),
            children,
            mods,
        },
        "gradient" => Plan::Gradient {
            kind: node
                .props
                .gradient
                .clone()
                .unwrap_or_else(|| "linear".to_string()),
            start: node.props.fill.or(node.props.color).map(Paint::from_rgba),
            end: node.props.tint.map(Paint::from_rgba),
            mods,
        },
        "datePicker" => Plan::DatePicker {
            title: node.props.title.clone().unwrap_or_default(),
            text: node.props.text.clone().unwrap_or_default(),
            color: node.props.color.map(Paint::from_rgba),
            mods,
        },
        "colorPicker" => Plan::ColorPicker {
            title: node.props.title.clone().unwrap_or_default(),
            fill: node.props.fill.map(Paint::from_rgba),
            color: node.props.color.map(Paint::from_rgba),
            mods,
        },
        _ => {
            let name = node
                .props
                .type_name
                .clone()
                .unwrap_or_else(|| node.kind.clone());
            let mut extra = children;
            for marker in &node.props.markers {
                extra.push(Plan::Text {
                    text: marker.clone(),
                    size: 13.0,
                    weight: 400.0,
                    color: Paint {
                        r: 0.2,
                        g: 0.2,
                        b: 0.2,
                        a: 1.0,
                    },
                    align: "leading".to_string(),
                    max_lines: Some(1),
                    wrap: false,
                    mono: false,
                    mods: Vec::new(),
                });
            }
            Plan::Unsupported {
                name,
                children: extra,
            }
        }
    }
}

fn lower_mod(src: &SceneMod) -> Mod {
    Mod {
        kind: src.kind.clone(),
        amount: src.amount.map(|v| v as f32),
        edges: src.edges.clone(),
        width: src.width.map(|v| v as f32),
        height: src.height.map(|v| v as f32),
        min_width: src.min_width.map(|v| v as f32),
        max_width: src.max_width.map(|v| v as f32),
        min_height: src.min_height.map(|v| v as f32),
        max_height: src.max_height.map(|v| v as f32),
        color: src.color.map(Paint::from_rgba),
        radius: src.radius.map(|v| v as f32),
        opacity: src.opacity.map(|v| v as f32),
        x: src.x.map(|v| v as f32),
        y: src.y.map(|v| v as f32),
        blur: src.blur.map(|v| v as f32),
        label: src.label.clone(),
    }
}

fn collect_sheets(node: &SceneNode) -> Vec<Plan> {
    let mut out = Vec::new();
    walk_sheets(node, &mut out);
    out
}

fn walk_sheets(node: &SceneNode, out: &mut Vec<Plan>) {
    if matches!(
        node.kind.as_str(),
        "sheet" | "alert" | "confirmationDialog" | "popover" | "cover"
    ) {
        out.push(Plan::Sheet {
            id: node.id.clone(),
            fill: node.props.fill.or(node.props.color).map(Paint::from_rgba),
            children: node.children.iter().flat_map(lower_list).collect(),
        });
        return;
    }
    for child in &node.children {
        walk_sheets(child, out);
    }
}
