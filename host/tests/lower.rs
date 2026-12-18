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
