use swiftui_preview::{lower_root, parse_scene};

#[test]
fn stacks_text_button_and_title() {
    let scene = parse_scene(include_str!("fixtures/stack.json")).unwrap();
    let plan = format!("{:?}", lower_root(&scene));
    assert!(plan.contains("ClearAir"), "{plan}");
    assert!(plan.contains("Harbor"), "{plan}");
    assert!(plan.contains("borderedProminent"), "{plan}");
    assert!(plan.contains("padding"), "{plan}");
}

#[test]
fn rejects_guest_error_payload() {
    let err = parse_scene(r#"{"id":"e","kind":"error","props":{"text":"boom"}}"#).unwrap_err();
    assert!(err.contains("boom"));
}

#[test]
fn lowers_slider_tab_and_alert() {
    let scene = parse_scene(
        r#"{"id":"root","kind":"vstack","props":{},"children":[
            {"id":"s","kind":"slider","props":{"value":0.4,"minValue":0,"maxValue":1}},
            {"id":"t","kind":"tabView","props":{"selected":"a","tabs":[{"tag":"a","label":"One"}]},"children":[{"id":"p","kind":"text","props":{"text":"Page"}}]},
            {"id":"a","kind":"alert","props":{"title":"Hi"},"children":[{"id":"at","kind":"text","props":{"text":"Hi"}}]}
        ]}"#,
    )
    .unwrap();
    let plan = format!("{:?}", lower_root(&scene));
    assert!(plan.contains("Slider"), "{plan}");
    assert!(plan.contains("TabView"), "{plan}");
    assert!(plan.contains("Overlay"), "{plan}");
}
