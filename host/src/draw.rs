use std::fs;
use std::path::Path;

use rune::{edit_access, Align, Color, Family, OwnedIcon, ScrollSpec, SurfaceFit, TextStyle};

use crate::hoststate::{Cmd, HostState};
use crate::plan::{lower_root, Mod, Paint, Plan};
use crate::scene::SceneNode;

struct DrawEnv<'a> {
    resource_dir: &'a Path,
    symbol_dir: &'a Path,
    host: Option<&'a HostState>,
    theme: &'a str,
}

pub fn draw_root(
    scene: &SceneNode,
    resource_dir: &Path,
    symbol_dir: &Path,
    theme: &str,
) -> rune::El {
    let env = DrawEnv {
        resource_dir,
        symbol_dir,
        host: None,
        theme,
    };
    let mut root = draw(&lower_root(scene), &env);
    root = root.w_full().h_full();
    root
}

pub fn draw_window(state: &HostState, _: &mut rune::Cx<HostState>) -> rune::El {
    let env = DrawEnv {
        resource_dir: &state.resource_dir,
        symbol_dir: &state.symbol_dir,
        host: Some(state),
        theme: &state.theme,
    };
    let mut page = rune::col()
        .w_full()
        .h_full()
        .fill(Color {
            r: 0.16,
            g: 0.16,
            b: 0.18,
            a: 1.0,
        })
        .padding(12.0)
        .gap(8.0);
    page.push_child(toolbar(state));
    if state.type_menu {
        page.push_child(type_menu(state));
    }
    let mut screen = rune::el()
        .w(state.size.0)
        .h(state.size.1)
        .radius(28.0)
        .clip_rounded(28.0);
    screen.push_child(draw(&lower_root(&state.scene), &env).w_full().h_full());
    let mut bezel = rune::col().padding(10.0).radius(40.0).fill(Color {
        r: 0.05,
        g: 0.05,
        b: 0.06,
        a: 1.0,
    });
    bezel.push_child(screen);
    let mut stage = rune::el();
    stage.push_child(bezel);
    if let Some(err) = &state.error {
        stage.push_child(error_overlay(err).absolute(0.0, 0.0));
    }
    page.push_child(stage);
    page
}

fn toolbar(state: &HostState) -> rune::El {
    let theme = state.theme.clone();
    let mut bar = rune::row().w_full().h(40.0).px(8.0).items_center().gap(8.0);
    bar.push_child(
        rune::text(state.preview_name.clone())
            .font(TextStyle::new(14.0, 600.0))
            .color(Color {
                r: 0.95,
                g: 0.95,
                b: 0.96,
                a: 1.0,
            })
            .grow(1.0),
    );
    let mut theme_btn = chip(&theme);
    theme_btn = theme_btn
        .key("chrome/theme")
        .on_press(move |s: &mut HostState| {
            s.theme = if theme == "dark" {
                "light".to_string()
            } else {
                "dark".to_string()
            };
            s.pending.push(Cmd::Env);
        });
    bar.push_child(theme_btn);
    let type_label = state.dynamic_type.clone();
    let mut type_btn = chip(&type_label);
    type_btn = type_btn.key("chrome/type").on_press(|s: &mut HostState| {
        s.type_menu = !s.type_menu;
    });
    bar.push_child(type_btn);
    bar.push_child(
        rune::text(state.status.clone())
            .font(TextStyle::new(12.0, 400.0))
            .color(Color {
                r: 0.75,
                g: 0.78,
                b: 0.82,
                a: 1.0,
            }),
    );
    bar
}

fn type_menu(state: &HostState) -> rune::El {
    let mut row = rune::row().gap(4.0).w_full();
    for name in TYPE_SIZES {
        let label = (*name).to_string();
        let mut item = chip(name);
        if state.dynamic_type == *name {
            item = item.fill(Color {
                r: 0.0,
                g: 0.48,
                b: 1.0,
                a: 1.0,
            });
        }
        item = item
            .key(format!("chrome/type/{name}"))
            .on_press(move |s: &mut HostState| {
                s.dynamic_type = label.clone();
                s.type_menu = false;
                s.pending.push(Cmd::Env);
            });
        row.push_child(item);
    }
    row
}

fn chip(label: &str) -> rune::El {
    let mut el = rune::el().px(8.0).py(4.0).radius(8.0).fill(Color {
        r: 0.28,
        g: 0.28,
        b: 0.32,
        a: 1.0,
    });
    el.push_child(
        rune::text(label.to_string())
            .font(TextStyle::new(12.0, 600.0))
            .color(Color {
                r: 1.0,
                g: 1.0,
                b: 1.0,
                a: 1.0,
            }),
    );
    el
}

fn error_overlay(message: &str) -> rune::El {
    let shown = tail_lines(message, 40);
    let mut scrim = rune::col().w_full().h_full().padding(16.0).fill(Color {
        r: 0.0,
        g: 0.0,
        b: 0.0,
        a: 0.55,
    });
    let mut panel = rune::col()
        .w_full()
        .max_h(320.0)
        .padding(12.0)
        .gap(8.0)
        .radius(12.0)
        .fill(Color {
            r: 0.07,
            g: 0.07,
            b: 0.09,
            a: 0.96,
        });
    panel.push_child(
        rune::text("Build failed".to_string())
            .font(TextStyle::new(13.0, 700.0))
            .color(Color {
                r: 1.0,
                g: 0.75,
                b: 0.65,
                a: 1.0,
            }),
    );
    let mut body = rune::col()
        .scroll(ScrollSpec {
            stick_bottom: false,
        })
        .w_full()
        .max_h(250.0);
    body.push_child(
        rune::text(shown)
            .font(TextStyle::new(11.0, 400.0).family(Family::Mono))
            .color(Color {
                r: 0.95,
                g: 0.9,
                b: 0.84,
                a: 1.0,
            })
            .wrap(),
    );
    panel.push_child(body);
    scrim.push_child(panel);
    scrim
}

fn tail_lines(message: &str, keep: usize) -> String {
    let lines: Vec<&str> = message.lines().collect();
    if lines.len() <= keep {
        return message.to_string();
    }
    lines[lines.len() - keep..].join("\n")
}

const TYPE_SIZES: &[&str] = &[
    "xSmall",
    "small",
    "medium",
    "large",
    "xLarge",
    "xxLarge",
    "xxxLarge",
    "accessibility1",
    "accessibility2",
    "accessibility3",
    "accessibility4",
    "accessibility5",
];

fn draw(plan: &Plan, env: &DrawEnv<'_>) -> rune::El {
    let resource_dir = env.resource_dir;
    let symbol_dir = env.symbol_dir;
    match plan {
        Plan::Empty => rune::el(),
        Plan::Col {
            gap,
            align,
            children,
            mods,
        } => {
            let mut el = rune::col().w_full().gap(*gap);
            el = align_cross(el, align, true);
            for child in children {
                el.push_child(draw(child, env));
            }
            apply_mods(el, mods)
        }
        Plan::Row {
            gap,
            align,
            children,
            mods,
        } => {
            let mut el = rune::row().gap(*gap);
            el = align_cross(el, align, false);
            for child in children {
                el.push_child(draw(child, env));
            }
            apply_mods(el, mods)
        }
        Plan::Z { children, mods } => {
            let mut el = rune::el().w_full();
            for (index, child) in children.iter().enumerate() {
                let mut child_el = draw(child, env);
                if index > 0 {
                    child_el = child_el.absolute(0.0, 0.0);
                }
                el.push_child(child_el);
            }
            apply_mods(el, mods)
        }
        Plan::Text {
            text,
            size,
            weight,
            color,
            align,
            max_lines,
            wrap,
            mono,
            mods,
        } => {
            let mut style = TextStyle::new(*size, *weight).lh(size * 1.25);
            if *mono {
                style = style.features("'tnum' 1");
            }
            let mut el = rune::text(text.clone()).font(style).color(paint(*color));
            if *wrap {
                el = el.wrap();
            }
            if let Some(lines) = max_lines {
                el = el.max_lines(*lines as usize);
            }
            el = el.align(match align.as_str() {
                "center" => Align::Center,
                "trailing" => Align::End,
                _ => Align::Start,
            });
            apply_mods(el, mods)
        }
        Plan::Button {
            id,
            style,
            tint,
            children,
            mods,
        } => {
            let mut el = rune::row()
                .gap(8.0)
                .px(16.0)
                .py(10.0)
                .radius(12.0)
                .role("button");
            match style.as_str() {
                "borderedProminent" => el = el.fill(paint(*tint)),
                "plain" => {}
                _ => el = el.fill(default_button_fill(draw_theme(env))),
            }
            for child in children {
                el.push_child(draw(child, env));
            }
            if env.host.is_some() {
                let hit = id.clone();
                el = el.key(hit.clone()).on_press(move |s: &mut HostState| {
                    s.pending.push(Cmd::Tap(hit.clone()));
                });
            }
            apply_mods(el, mods)
        }
        Plan::Scroll { children, mods, .. } => {
            let mut el = rune::col()
                .scroll(ScrollSpec {
                    stick_bottom: false,
                })
                .w_full()
                .grow(1.0)
                .min_h(160.0)
                .gap(0.0);
            for child in children {
                el.push_child(draw(child, env).w_full().py(8.0).px(4.0));
                el.push_child(rune::el().h(1.0).w_full().fill(Color {
                    r: 0.5,
                    g: 0.5,
                    b: 0.5,
                    a: 0.28,
                }));
            }
            apply_mods(el, mods)
        }
        Plan::Section {
            header,
            children,
            mods,
        } => {
            let mut el = rune::col().w_full().gap(4.0).py(6.0);
            if !header.is_empty() {
                el.push_child(
                    rune::text(header.clone())
                        .font(TextStyle::new(13.0, 600.0))
                        .color(theme_muted(draw_theme(env))),
                );
            }
            for child in children {
                el.push_child(draw(child, env).w_full());
            }
            apply_mods(el, mods)
        }
        Plan::Nav {
            id,
            title,
            back,
            fill,
            bar,
            title_color,
            children,
            mods,
        } => {
            let page_fill = fill.map(paint).unwrap_or(Color {
                r: 1.0,
                g: 1.0,
                b: 1.0,
                a: 1.0,
            });
            let bar_fill = bar.map(paint).unwrap_or(Color {
                r: 0.95,
                g: 0.95,
                b: 0.97,
                a: 1.0,
            });
            let title_ink = title_color.map(paint).unwrap_or(Color {
                r: 0.0,
                g: 0.0,
                b: 0.0,
                a: 1.0,
            });
            let mut page = rune::col().w_full().h_full().fill(page_fill);
            let mut bar_el = rune::row()
                .w_full()
                .h(52.0)
                .px(16.0)
                .items_center()
                .gap(8.0)
                .fill(bar_fill);
            if *back {
                let mut back_el =
                    rune::text("Back")
                        .font(TextStyle::new(17.0, 400.0))
                        .color(Color {
                            r: 0.0,
                            g: 0.48,
                            b: 1.0,
                            a: 1.0,
                        });
                if env.host.is_some() {
                    let hit = id.clone();
                    back_el =
                        back_el
                            .key(format!("{hit}/back"))
                            .on_press(move |s: &mut HostState| {
                                s.pending.push(Cmd::NavPop(hit.clone()));
                            });
                }
                bar_el.push_child(back_el);
            }
            if !title.is_empty() {
                bar_el.push_child(
                    rune::text(title.clone())
                        .font(TextStyle::new(17.0, 600.0))
                        .color(title_ink),
                );
            }
            page.push_child(bar_el);
            let mut body = rune::col().w_full().grow(1.0).min_h(0.0);
            for child in children {
                body.push_child(draw(child, env));
            }
            page.push_child(body);
            apply_mods(page, mods)
        }
        Plan::Field {
            id,
            text,
            placeholder,
            color,
            mods,
        } => {
            if env.host.is_some() {
                if let Some(edit) = env.host.and_then(|host| host.fields.get(id)) {
                    let hit = id.clone();
                    let input = rune::text_input(edit, TextStyle::new(17.0, 400.0))
                        .single_line()
                        .w_full()
                        .key(hit.clone())
                        .placeholder(
                            placeholder.clone(),
                            Color {
                                r: 0.55,
                                g: 0.55,
                                b: 0.58,
                                a: 1.0,
                            },
                        )
                        .on_edit(edit_access(move |s: &mut HostState| {
                            crate::hoststate::field_slot(s, &hit)
                        }));
                    let mut el = rune::el()
                        .w_full()
                        .px(12.0)
                        .py(10.0)
                        .radius(10.0)
                        .fill(field_surface(draw_theme(env)));
                    el.push_child(input);
                    return apply_mods(el, mods);
                }
            }
            let empty = text.is_empty();
            let shown = if empty {
                placeholder.clone()
            } else {
                text.clone()
            };
            let ink = if empty {
                Color {
                    r: 0.55,
                    g: 0.55,
                    b: 0.58,
                    a: 1.0,
                }
            } else {
                color.map(paint).unwrap_or(Color {
                    r: 0.0,
                    g: 0.0,
                    b: 0.0,
                    a: 1.0,
                })
            };
            let mut el = rune::el()
                .w_full()
                .px(12.0)
                .py(10.0)
                .radius(10.0)
                .fill(field_surface(draw_theme(env)));
            el.push_child(
                rune::text(shown)
                    .font(TextStyle::new(17.0, 400.0))
                    .color(ink),
            );
            apply_mods(el, mods)
        }
        Plan::Toggle {
            id,
            title,
            on,
            tint,
            color,
            mods,
        } => {
            let ink = color.map(paint).unwrap_or(Color {
                r: 0.0,
                g: 0.0,
                b: 0.0,
                a: 1.0,
            });
            let track = if *on {
                paint(*tint)
            } else {
                Color {
                    r: 0.78,
                    g: 0.78,
                    b: 0.8,
                    a: 1.0,
                }
            };
            let knob = rune::el()
                .size(18.0, 18.0)
                .radius(9.0)
                .fill(Color {
                    r: 1.0,
                    g: 1.0,
                    b: 1.0,
                    a: 1.0,
                })
                .absolute(if *on { 18.0 } else { 2.0 }, 2.0);
            let mut switch = rune::el().size(38.0, 22.0).radius(11.0).fill(track);
            switch.push_child(knob);
            let mut row = rune::row().w_full().items_center();
            row.push_child(
                rune::text(title.clone())
                    .font(TextStyle::new(17.0, 400.0))
                    .color(ink)
                    .grow(1.0),
            );
            row.push_child(switch);
            if env.host.is_some() {
                let hit = id.clone();
                row = row.key(hit.clone()).on_press(move |s: &mut HostState| {
                    s.pending.push(Cmd::Tap(hit.clone()));
                });
            }
            apply_mods(row, mods)
        }
        Plan::Picker {
            id,
            style,
            selection,
            options,
            mods,
        } => {
            let mut row = rune::row().gap(4.0).w_full();
            for (tag, label) in options {
                let selected = tag == selection;
                let mut chip = rune::el().px(10.0).py(6.0).radius(8.0);
                chip = if selected {
                    chip.fill(Color {
                        r: 0.0,
                        g: 0.48,
                        b: 1.0,
                        a: 1.0,
                    })
                } else {
                    chip.fill(picker_chip_surface(draw_theme(env)))
                };
                let ink = if selected {
                    Color {
                        r: 1.0,
                        g: 1.0,
                        b: 1.0,
                        a: 1.0,
                    }
                } else {
                    picker_chip_ink_unselected(draw_theme(env))
                };
                chip.push_child(
                    rune::text(label.clone())
                        .font(TextStyle::new(13.0, 600.0))
                        .color(ink),
                );
                if env.host.is_some() {
                    let hit = id.clone();
                    let tag_hit = tag.clone();
                    chip =
                        chip.key(format!("{hit}/{tag_hit}"))
                            .on_press(move |s: &mut HostState| {
                                s.pending.push(Cmd::Select {
                                    id: hit.clone(),
                                    tag: tag_hit.clone(),
                                });
                            });
                }
                row.push_child(chip);
                if env.host.is_none() && style == "menu" {
                    break;
                }
            }
            apply_mods(row, mods)
        }
        Plan::Progress {
            value,
            total,
            title,
            mods,
        } => {
            let total = if *total <= 0.0 { 1.0 } else { *total };
            let frac = value.unwrap_or(0.35).clamp(0.0, total) / total;
            let mut col = rune::col().w_full().gap(6.0);
            if !title.is_empty() {
                col.push_child(
                    rune::text(title.clone())
                        .font(TextStyle::new(13.0, 400.0))
                        .color(theme_ink(draw_theme(env))),
                );
            }
            let mut bar = rune::row().w_full().h(6.0);
            bar.push_child(rune::el().h(6.0).grow(frac.max(0.02)).fill(Color {
                r: 0.0,
                g: 0.48,
                b: 1.0,
                a: 1.0,
            }));
            bar.push_child(rune::el().h(6.0).grow((1.0 - frac).max(0.02)).fill(Color {
                r: 0.85,
                g: 0.85,
                b: 0.88,
                a: 1.0,
            }));
            col.push_child(bar);
            apply_mods(col, mods)
        }
        Plan::Symbol { name, mods } => apply_mods(symbol(name, symbol_dir), mods),
        Plan::Image { name, mods } => apply_mods(image(name, resource_dir, draw_theme(env)), mods),
        Plan::Shape {
            shape,
            radius,
            fill,
            mods,
        } => {
            let mut el = rune::el();
            if let Some(color) = fill {
                el = el.fill(paint(*color));
            }
            match shape.as_str() {
                "circle" => el = el.size(44.0, 44.0).radius(22.0).clip_rounded(22.0),
                "capsule" => el = el.h(28.0).w(72.0).radius(14.0).clip_rounded(14.0),
                _ => el = el.h(36.0).w_full().radius(*radius).clip_rounded(*radius),
            }
            apply_mods(el, mods)
        }
        Plan::Slider {
            id,
            value,
            min,
            max,
            tint,
            mods,
        } => {
            let span = if *max > *min { *max - *min } else { 1.0 };
            let frac = ((*value - *min) / span).clamp(0.0, 1.0);
            let mut bar = rune::row().w_full().h(8.0).radius(4.0);
            bar.push_child(rune::el().h(8.0).grow(frac.max(0.02)).fill(paint(*tint)));
            bar.push_child(
                rune::el()
                    .h(8.0)
                    .grow((1.0 - frac).max(0.02))
                    .fill(field_surface(draw_theme(env))),
            );
            if env.host.is_some() {
                let hit = id.clone();
                bar = bar.key(hit.clone()).on_press(move |s: &mut HostState| {
                    s.pending.push(Cmd::Tap(hit.clone()));
                });
            }
            apply_mods(bar, mods)
        }
        Plan::Stepper {
            id,
            title,
            value,
            mods,
        } => {
            let ink = theme_ink(draw_theme(env));
            let mut row = rune::row().w_full().items_center().gap(8.0);
            row.push_child(
                rune::text(title.clone())
                    .font(TextStyle::new(17.0, 400.0))
                    .color(ink)
                    .grow(1.0),
            );
            row.push_child(
                rune::text(format!("{value:.0}"))
                    .font(TextStyle::new(17.0, 600.0))
                    .color(ink),
            );
            let mut plus = rune::el()
                .px(10.0)
                .py(6.0)
                .radius(8.0)
                .fill(default_button_fill(draw_theme(env)));
            plus.push_child(rune::text("+").font(TextStyle::new(17.0, 600.0)).color(ink));
            row.push_child(plus);
            if env.host.is_some() {
                let hit = id.clone();
                row = row.key(hit.clone()).on_press(move |s: &mut HostState| {
                    s.pending.push(Cmd::Tap(hit.clone()));
                });
            }
            apply_mods(row, mods)
        }
        Plan::Gauge {
            title,
            value,
            min,
            max,
            tint,
            mods,
        } => {
            let span = if *max > *min { *max - *min } else { 1.0 };
            let frac = ((*value - *min) / span).clamp(0.0, 1.0);
            let mut col = rune::col().w_full().gap(6.0);
            if !title.is_empty() {
                col.push_child(
                    rune::text(title.clone())
                        .font(TextStyle::new(13.0, 400.0))
                        .color(theme_ink(draw_theme(env))),
                );
            }
            let mut bar = rune::row().w_full().h(8.0).radius(4.0);
            bar.push_child(rune::el().h(8.0).grow(frac.max(0.02)).fill(paint(*tint)));
            bar.push_child(
                rune::el()
                    .h(8.0)
                    .grow((1.0 - frac).max(0.02))
                    .fill(field_surface(draw_theme(env))),
            );
            col.push_child(bar);
            apply_mods(col, mods)
        }
        Plan::SecureField {
            id,
            text,
            placeholder,
            color,
            mods,
        } => {
            let shown = if text.is_empty() {
                placeholder.clone()
            } else {
                "*".repeat(text.chars().count())
            };
            field_like(
                env,
                FieldDraw {
                    id,
                    text,
                    placeholder,
                    color: *color,
                    mods,
                    masked: Some(shown),
                    multiline: false,
                },
            )
        }
        Plan::TextEditor {
            id,
            text,
            color,
            mods,
        } => field_like(
            env,
            FieldDraw {
                id,
                text,
                placeholder: "",
                color: *color,
                mods,
                masked: None,
                multiline: true,
            },
        ),
        Plan::TabView {
            id,
            selected,
            tabs,
            fill,
            bar,
            children,
            mods,
        } => {
            let page_fill = fill.map(paint).unwrap_or(theme_page(draw_theme(env)));
            let bar_fill = bar.map(paint).unwrap_or(field_surface(draw_theme(env)));
            let mut page = rune::col().w_full().h_full().fill(page_fill);
            let mut body = rune::col().w_full().grow(1.0).min_h(0.0);
            for child in children {
                body.push_child(draw(child, env));
            }
            page.push_child(body);
            let mut tabs_row = rune::row().w_full().h(48.0).fill(bar_fill).items_center();
            for (tag, label) in tabs {
                let selected_tab = tag == selected;
                let mut chip = rune::el().px(10.0).py(8.0).grow(1.0);
                chip.push_child(
                    rune::text(label.clone())
                        .font(TextStyle::new(
                            12.0,
                            if selected_tab { 700.0 } else { 400.0 },
                        ))
                        .color(if selected_tab {
                            Color {
                                r: 0.0,
                                g: 0.48,
                                b: 1.0,
                                a: 1.0,
                            }
                        } else {
                            theme_ink(draw_theme(env))
                        }),
                );
                if env.host.is_some() {
                    let hit = id.clone();
                    let tag_hit = tag.clone();
                    chip =
                        chip.key(format!("{hit}/{tag_hit}"))
                            .on_press(move |s: &mut HostState| {
                                s.pending.push(Cmd::Select {
                                    id: hit.clone(),
                                    tag: tag_hit.clone(),
                                });
                            });
                }
                tabs_row.push_child(chip);
            }
            page.push_child(tabs_row);
            apply_mods(page, mods)
        }
        Plan::Menu { id, children, mods } => {
            let mut col = rune::col().gap(6.0).w_full();
            for (index, child) in children.iter().enumerate() {
                if index == 0 {
                    let mut label = draw(child, env);
                    if env.host.is_some() {
                        let hit = id.clone();
                        label = label.key(hit.clone()).on_press(move |s: &mut HostState| {
                            s.pending.push(Cmd::Tap(hit.clone()));
                        });
                    }
                    col.push_child(label);
                } else {
                    col.push_child(draw(child, env));
                }
            }
            apply_mods(col, mods)
        }
        Plan::Link {
            title_children,
            mods,
        } => {
            let mut row = rune::row().gap(4.0);
            for child in title_children {
                row.push_child(draw(child, env));
            }
            apply_mods(row, mods)
        }
        Plan::Disclosure {
            id,
            title,
            expanded,
            children,
            mods,
        } => {
            let mut col = rune::col().w_full().gap(6.0);
            let mark = if *expanded { "v" } else { ">" };
            let mut header = rune::row().w_full().items_center().gap(8.0);
            header.push_child(
                rune::text(format!("{mark} {title}"))
                    .font(TextStyle::new(17.0, 600.0))
                    .color(theme_ink(draw_theme(env))),
            );
            if env.host.is_some() {
                let hit = id.clone();
                header = header.key(hit.clone()).on_press(move |s: &mut HostState| {
                    s.pending.push(Cmd::Tap(hit.clone()));
                });
            }
            col.push_child(header);
            if *expanded {
                for child in children.iter().skip(1) {
                    col.push_child(draw(child, env));
                }
            }
            apply_mods(col, mods)
        }
        Plan::GroupBox {
            title,
            fill,
            children,
            mods,
        } => {
            let mut col = rune::col()
                .w_full()
                .padding(12.0)
                .gap(8.0)
                .radius(12.0)
                .fill(fill.map(paint).unwrap_or(field_surface(draw_theme(env))));
            if !title.is_empty() {
                col.push_child(
                    rune::text(title.clone())
                        .font(TextStyle::new(13.0, 600.0))
                        .color(theme_muted(draw_theme(env))),
                );
            }
            for child in children {
                col.push_child(draw(child, env));
            }
            apply_mods(col, mods)
        }
        Plan::Labeled { children, mods } => {
            let mut row = rune::row().w_full().items_center().gap(8.0);
            for (index, child) in children.iter().enumerate() {
                let mut item = draw(child, env);
                if index == 0 {
                    item = item.grow(1.0);
                }
                row.push_child(item);
            }
            apply_mods(row, mods)
        }
        Plan::Unavailable {
            title,
            children,
            mods,
        } => {
            let mut col = rune::col().w_full().padding(16.0).gap(8.0).items_center();
            if !title.is_empty() {
                col.push_child(
                    rune::text(title.clone())
                        .font(TextStyle::new(20.0, 600.0))
                        .color(theme_ink(draw_theme(env))),
                );
            }
            for child in children {
                col.push_child(draw(child, env));
            }
            apply_mods(col, mods)
        }
        Plan::Gradient {
            start, end, mods, ..
        } => {
            let mut row = rune::row().w_full().h(24.0).radius(8.0);
            row.push_child(
                rune::el()
                    .h(24.0)
                    .grow(1.0)
                    .fill(start.map(paint).unwrap_or(Color {
                        r: 0.0,
                        g: 0.48,
                        b: 1.0,
                        a: 1.0,
                    })),
            );
            row.push_child(
                rune::el()
                    .h(24.0)
                    .grow(1.0)
                    .fill(end.map(paint).unwrap_or(Color {
                        r: 0.19,
                        g: 0.69,
                        b: 0.78,
                        a: 1.0,
                    })),
            );
            apply_mods(row, mods)
        }
        Plan::DatePicker {
            title,
            text,
            color,
            mods,
        } => {
            let ink = color.map(paint).unwrap_or(theme_ink(draw_theme(env)));
            let mut row = rune::row().w_full().items_center();
            row.push_child(
                rune::text(title.clone())
                    .font(TextStyle::new(17.0, 400.0))
                    .color(ink)
                    .grow(1.0),
            );
            row.push_child(
                rune::text(text.clone())
                    .font(TextStyle::new(15.0, 400.0))
                    .color(theme_muted(draw_theme(env))),
            );
            apply_mods(row, mods)
        }
        Plan::ColorPicker {
            title,
            fill,
            color,
            mods,
        } => {
            let ink = color.map(paint).unwrap_or(theme_ink(draw_theme(env)));
            let mut row = rune::row().w_full().items_center().gap(8.0);
            row.push_child(
                rune::text(title.clone())
                    .font(TextStyle::new(17.0, 400.0))
                    .color(ink)
                    .grow(1.0),
            );
            row.push_child(rune::el().size(28.0, 28.0).radius(14.0).fill(
                fill.map(paint).unwrap_or(Color {
                    r: 0.19,
                    g: 0.69,
                    b: 0.78,
                    a: 1.0,
                }),
            ));
            apply_mods(row, mods)
        }
        Plan::Spacer => rune::spacer(),
        Plan::Divider => rune::el().h(1.0).w_full().fill(Color {
            r: 0.5,
            g: 0.5,
            b: 0.5,
            a: 0.35,
        }),
        Plan::Unsupported { name, children } => {
            let mut el = rune::col()
                .padding(8.0)
                .gap(4.0)
                .border(
                    1.0,
                    Color {
                        r: 0.45,
                        g: 0.45,
                        b: 0.5,
                        a: 1.0,
                    },
                )
                .border_dash(4.0, 3.0);
            el.push_child(
                rune::text(name.clone())
                    .font(TextStyle::new(13.0, 600.0))
                    .color(theme_ink(draw_theme(env))),
            );
            for child in children {
                el.push_child(draw(child, env));
            }
            el
        }
        Plan::Sheet { .. } => rune::el(),
        Plan::Overlay { body, sheets } => {
            let mut el = rune::el().w_full().h_full();
            el.push_child(draw(body, env).w_full().h_full());
            for sheet in sheets {
                el.push_child(draw_sheet(sheet, env).absolute(0.0, 0.0));
            }
            el
        }
    }
}

fn draw_sheet(plan: &Plan, env: &DrawEnv<'_>) -> rune::El {
    let Plan::Sheet { id, fill, children } = plan else {
        return draw(plan, env);
    };
    let panel_fill = fill.map(paint).unwrap_or(Color {
        r: 1.0,
        g: 1.0,
        b: 1.0,
        a: 1.0,
    });
    let mut scrim = rune::col().w_full().h_full().fill(Color {
        r: 0.0,
        g: 0.0,
        b: 0.0,
        a: 0.4,
    });
    scrim.push_child(rune::spacer());
    let mut panel = rune::col()
        .w_full()
        .padding(20.0)
        .gap(12.0)
        .fill(panel_fill)
        .radius(16.0);
    for child in children {
        panel.push_child(draw(child, env));
    }
    scrim.push_child(panel);
    if env.host.is_some() {
        let hit = id.clone();
        scrim = scrim
            .key(format!("{hit}/scrim"))
            .on_background_press(move |s: &mut HostState| {
                s.pending.push(Cmd::Dismiss(hit.clone()));
            });
    }
    scrim
}

fn align_cross(el: rune::El, align: &str, vertical_stack: bool) -> rune::El {
    if vertical_stack {
        match align {
            "leading" | "top" => el.items_start(),
            "trailing" | "bottom" => el.items_end(),
            _ => el.items_center(),
        }
    } else {
        match align {
            "top" | "leading" => el.items_start(),
            "bottom" | "trailing" => el.items_end(),
            _ => el.items_center(),
        }
    }
}

fn apply_mods(mut el: rune::El, mods: &[Mod]) -> rune::El {
    for m in mods {
        el = apply_mod(el, m);
    }
    el
}

fn apply_mod(el: rune::El, m: &Mod) -> rune::El {
    match m.kind.as_str() {
        "padding" => apply_padding(el, m),
        "frame" => apply_frame(el, m),
        "background" => {
            if let Some(color) = m.color {
                el.fill(paint(color))
            } else {
                el
            }
        }
        "opacity" => el.opacity(m.opacity.unwrap_or(1.0)),
        "cornerRadius" | "clipShape" => {
            let radius = m.radius.unwrap_or(0.0);
            el.radius(radius).clip_rounded(radius)
        }
        "shadow" => {
            let color = m.color.map(paint).unwrap_or(Color {
                r: 0.0,
                g: 0.0,
                b: 0.0,
                a: 0.25,
            });
            el.shadow(m.y.unwrap_or(0.0), m.blur.unwrap_or(0.0) * 2.0, color)
        }
        "border" => {
            let color = m.color.map(paint).unwrap_or(Color {
                r: 0.0,
                g: 0.0,
                b: 0.0,
                a: 1.0,
            });
            el.border(m.width.unwrap_or(1.0), color)
        }
        "hidden" => el.opacity(0.0),
        "blur" => el.opacity(0.92),
        "scaleEffect" => el,
        "rotationEffect" => el,
        "offset" => el,
        "clipped" => el,
        "accessibilityLabel" => {
            if let Some(label) = &m.label {
                el.label(label.clone())
            } else {
                el
            }
        }
        _ => el,
    }
}

fn apply_padding(mut el: rune::El, m: &Mod) -> rune::El {
    let amount = m.amount.unwrap_or(16.0);
    if m.edges.is_empty() || m.edges.len() >= 4 {
        return el.padding(amount);
    }
    for edge in &m.edges {
        el = match edge.as_str() {
            "top" => el.pt(amount),
            "bottom" => el.pb(amount),
            "leading" | "left" => el.pl(amount),
            "trailing" | "right" => el.pr(amount),
            _ => el,
        };
    }
    el
}

fn apply_frame(mut el: rune::El, m: &Mod) -> rune::El {
    if let Some(width) = m.width {
        el = if width >= 9_000.0 {
            el.w_full()
        } else {
            el.w(width)
        };
    }
    if let Some(height) = m.height {
        el = if height >= 9_000.0 {
            el.h_full()
        } else {
            el.h(height)
        };
    }
    if let Some(width) = m.max_width {
        el = if width >= 9_000.0 {
            el.w_full()
        } else {
            el.max_w(width)
        };
    }
    if let Some(height) = m.max_height {
        el = if height >= 9_000.0 {
            el.h_full()
        } else {
            el.max_h(height)
        };
    }
    if let Some(width) = m.min_width {
        el = el.min_w(width);
    }
    if let Some(height) = m.min_height {
        el = el.min_h(height);
    }
    el
}

fn paint(color: Paint) -> Color {
    Color {
        r: color.r,
        g: color.g,
        b: color.b,
        a: color.a,
    }
}

fn draw_theme<'a>(env: &'a DrawEnv<'_>) -> &'a str {
    if let Some(host) = env.host {
        &host.theme
    } else {
        env.theme
    }
}

fn theme_is_dark(theme: &str) -> bool {
    theme == "dark"
}

fn theme_ink(theme: &str) -> Color {
    if theme_is_dark(theme) {
        Color {
            r: 0.95,
            g: 0.95,
            b: 0.97,
            a: 1.0,
        }
    } else {
        Color {
            r: 0.08,
            g: 0.08,
            b: 0.1,
            a: 1.0,
        }
    }
}

fn theme_muted(theme: &str) -> Color {
    if theme_is_dark(theme) {
        Color {
            r: 0.72,
            g: 0.72,
            b: 0.76,
            a: 1.0,
        }
    } else {
        Color {
            r: 0.35,
            g: 0.35,
            b: 0.4,
            a: 1.0,
        }
    }
}

fn theme_page(theme: &str) -> Color {
    if theme_is_dark(theme) {
        Color {
            r: 0.0,
            g: 0.0,
            b: 0.0,
            a: 1.0,
        }
    } else {
        Color {
            r: 1.0,
            g: 1.0,
            b: 1.0,
            a: 1.0,
        }
    }
}

struct FieldDraw<'a> {
    id: &'a str,
    text: &'a str,
    placeholder: &'a str,
    color: Option<Paint>,
    mods: &'a [Mod],
    masked: Option<String>,
    multiline: bool,
}

fn field_like(env: &DrawEnv<'_>, field: FieldDraw<'_>) -> rune::El {
    if env.host.is_some() {
        if let Some(edit) = env.host.and_then(|host| host.fields.get(field.id)) {
            let hit = field.id.to_string();
            let mut input = rune::text_input(edit, TextStyle::new(17.0, 400.0))
                .w_full()
                .key(hit.clone())
                .placeholder(
                    field.placeholder.to_string(),
                    Color {
                        r: 0.55,
                        g: 0.55,
                        b: 0.58,
                        a: 1.0,
                    },
                )
                .on_edit(edit_access(move |s: &mut HostState| {
                    crate::hoststate::field_slot(s, &hit)
                }));
            if !field.multiline {
                input = input.single_line();
            }
            let mut el = rune::el()
                .w_full()
                .px(12.0)
                .py(10.0)
                .radius(10.0)
                .fill(field_surface(draw_theme(env)));
            if field.multiline {
                el = el.min_h(72.0);
            }
            el.push_child(input);
            return apply_mods(el, field.mods);
        }
    }
    let empty = field.text.is_empty();
    let shown = if let Some(masked) = field.masked {
        if empty {
            field.placeholder.to_string()
        } else {
            masked
        }
    } else if empty {
        field.placeholder.to_string()
    } else {
        field.text.to_string()
    };
    let ink = if empty {
        Color {
            r: 0.55,
            g: 0.55,
            b: 0.58,
            a: 1.0,
        }
    } else {
        field.color.map(paint).unwrap_or(theme_ink(draw_theme(env)))
    };
    let mut el = rune::el()
        .w_full()
        .px(12.0)
        .py(10.0)
        .radius(10.0)
        .fill(field_surface(draw_theme(env)));
    if field.multiline {
        el = el.min_h(72.0);
    }
    el.push_child(
        rune::text(shown)
            .font(TextStyle::new(17.0, 400.0))
            .color(ink),
    );
    apply_mods(el, field.mods)
}

pub(crate) fn default_button_fill(theme: &str) -> Color {
    if theme_is_dark(theme) {
        Color {
            r: 0.22,
            g: 0.22,
            b: 0.26,
            a: 1.0,
        }
    } else {
        Color {
            r: 0.93,
            g: 0.93,
            b: 0.95,
            a: 1.0,
        }
    }
}

fn field_surface(theme: &str) -> Color {
    if theme_is_dark(theme) {
        Color {
            r: 0.22,
            g: 0.22,
            b: 0.26,
            a: 1.0,
        }
    } else {
        Color {
            r: 0.95,
            g: 0.95,
            b: 0.97,
            a: 1.0,
        }
    }
}

fn picker_chip_surface(theme: &str) -> Color {
    if theme_is_dark(theme) {
        Color {
            r: 0.28,
            g: 0.28,
            b: 0.32,
            a: 1.0,
        }
    } else {
        Color {
            r: 0.92,
            g: 0.92,
            b: 0.94,
            a: 1.0,
        }
    }
}

fn picker_chip_ink_unselected(theme: &str) -> Color {
    if theme_is_dark(theme) {
        Color {
            r: 0.92,
            g: 0.92,
            b: 0.95,
            a: 1.0,
        }
    } else {
        Color {
            r: 0.1,
            g: 0.1,
            b: 0.12,
            a: 1.0,
        }
    }
}

fn symbol(name: &str, symbol_dir: &Path) -> rune::El {
    let file = symbol_dir.join(format!("{name}.svg"));
    if let Ok(svg) = fs::read_to_string(&file) {
        let icon = OwnedIcon::svg(name.to_string(), svg);
        return rune::icon(icon, 18.0);
    }
    let letters: String = name
        .chars()
        .filter(|ch| ch.is_ascii_alphanumeric())
        .take(2)
        .collect();
    let mut el = rune::el().size(18.0, 18.0).radius(4.0).fill(Color {
        r: 0.75,
        g: 0.75,
        b: 0.8,
        a: 1.0,
    });
    el.push_child(
        rune::text(letters)
            .font(TextStyle::new(9.0, 700.0))
            .color(Color {
                r: 0.1,
                g: 0.1,
                b: 0.12,
                a: 1.0,
            }),
    );
    el
}

fn image(name: &str, resource_dir: &Path, theme: &str) -> rune::El {
    let candidates = [
        resource_dir.join(format!("{name}.png")),
        resource_dir
            .join("Assets.xcassets")
            .join(format!("{name}.imageset"))
            .join(format!("{name}.png")),
    ];
    for path in candidates {
        if let Some(pixels) = load_png(&path) {
            return rune::el()
                .w(64.0)
                .h(64.0)
                .pixels_fit(&pixels, SurfaceFit::Fit);
        }
    }
    let mut el = rune::el()
        .size(44.0, 44.0)
        .radius(8.0)
        .fill(field_surface(theme));
    el.push_child(
        rune::text(name.to_string())
            .font(TextStyle::new(10.0, 600.0))
            .color(theme_ink(theme)),
    );
    el
}

fn load_png(path: &Path) -> Option<rune::Pixels> {
    let file = fs::File::open(path).ok()?;
    let decoder = png::Decoder::new(file);
    let mut reader = decoder.read_info().ok()?;
    let mut buf = vec![0; reader.output_buffer_size()];
    let info = reader.next_frame(&mut buf).ok()?;
    let bytes = &buf[..info.buffer_size()];
    let rgba = match info.color_type {
        png::ColorType::Rgba => bytes.to_vec(),
        png::ColorType::Rgb => {
            let mut out = Vec::with_capacity(bytes.len() / 3 * 4);
            for chunk in bytes.chunks(3) {
                out.extend_from_slice(&[chunk[0], chunk[1], chunk[2], 255]);
            }
            out
        }
        _ => return None,
    };
    Some(rune::Pixels::from_rgba(info.width, info.height, rgba))
}

#[cfg(test)]
mod theme_tests {
    use super::*;

    fn luminance(color: &Color) -> f32 {
        0.2126 * color.r + 0.7152 * color.g + 0.0722 * color.b
    }

    #[test]
    fn default_button_fill_matches_theme() {
        let light = default_button_fill("light");
        let dark = default_button_fill("dark");
        assert!(luminance(&dark) < 0.35);
        assert!(luminance(&light) > 0.85);
        assert!(luminance(&dark) + 0.2 < luminance(&light));
    }

    #[test]
    fn theme_ink_stays_legible_on_page() {
        let light = theme_ink("light");
        let dark = theme_ink("dark");
        assert!(luminance(&light) < 0.2);
        assert!(luminance(&dark) > 0.85);
        let light_gap = (luminance(&theme_page("light")) - luminance(&light)).abs();
        let dark_gap = (luminance(&theme_page("dark")) - luminance(&dark)).abs();
        assert!(light_gap > 0.6);
        assert!(dark_gap > 0.6);
    }
}
