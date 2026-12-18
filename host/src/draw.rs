use std::fs;
use std::path::Path;

use rune::{Align, Color, OwnedIcon, ScrollSpec, SurfaceFit, TextStyle};

use crate::plan::{lower_root, Mod, Paint, Plan};
use crate::scene::SceneNode;

pub fn draw_root(scene: &SceneNode, resource_dir: &Path, symbol_dir: &Path) -> rune::El {
    let mut root = draw(&lower_root(scene), resource_dir, symbol_dir);
    root = root.w_full().h_full();
    root
}

fn draw(plan: &Plan, resource_dir: &Path, symbol_dir: &Path) -> rune::El {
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
                el.push_child(draw(child, resource_dir, symbol_dir));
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
                el.push_child(draw(child, resource_dir, symbol_dir));
            }
            apply_mods(el, mods)
        }
        Plan::Z { children, mods } => {
            let mut el = rune::el().w_full();
            for (index, child) in children.iter().enumerate() {
                let mut child_el = draw(child, resource_dir, symbol_dir);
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
                _ => {
                    el = el.fill(Color {
                        r: 0.93,
                        g: 0.93,
                        b: 0.95,
                        a: 1.0,
                    })
                }
            }
            for child in children {
                el.push_child(draw(child, resource_dir, symbol_dir));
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
                el.push_child(
                    draw(child, resource_dir, symbol_dir)
                        .w_full()
                        .py(8.0)
                        .px(4.0),
                );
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
                        .color(Color {
                            r: 0.35,
                            g: 0.35,
                            b: 0.4,
                            a: 1.0,
                        }),
                );
            }
            for child in children {
                el.push_child(draw(child, resource_dir, symbol_dir).w_full());
            }
            apply_mods(el, mods)
        }
        Plan::Nav {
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
                bar_el.push_child(rune::text("Back").font(TextStyle::new(17.0, 400.0)).color(
                    Color {
                        r: 0.0,
                        g: 0.48,
                        b: 1.0,
                        a: 1.0,
                    },
                ));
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
                body.push_child(draw(child, resource_dir, symbol_dir));
            }
            page.push_child(body);
            apply_mods(page, mods)
        }
        Plan::Field {
            text,
            placeholder,
            color,
            mods,
        } => {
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
                .fill(Color {
                    r: 0.95,
                    g: 0.95,
                    b: 0.97,
                    a: 1.0,
                });
            el.push_child(
                rune::text(shown)
                    .font(TextStyle::new(17.0, 400.0))
                    .color(ink),
            );
            apply_mods(el, mods)
        }
        Plan::Toggle {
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
            apply_mods(row, mods)
        }
        Plan::Picker {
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
                    chip.fill(Color {
                        r: 0.92,
                        g: 0.92,
                        b: 0.94,
                        a: 1.0,
                    })
                };
                let ink = if selected {
                    Color {
                        r: 1.0,
                        g: 1.0,
                        b: 1.0,
                        a: 1.0,
                    }
                } else {
                    Color {
                        r: 0.1,
                        g: 0.1,
                        b: 0.12,
                        a: 1.0,
                    }
                };
                chip.push_child(
                    rune::text(label.clone())
                        .font(TextStyle::new(13.0, 600.0))
                        .color(ink),
                );
                row.push_child(chip);
                if style == "menu" {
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
                col.push_child(rune::text(title.clone()).font(TextStyle::new(13.0, 400.0)));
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
        Plan::Image { name, mods } => apply_mods(image(name, resource_dir), mods),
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
                    .color(Color {
                        r: 0.25,
                        g: 0.25,
                        b: 0.3,
                        a: 1.0,
                    }),
            );
            for child in children {
                el.push_child(draw(child, resource_dir, symbol_dir));
            }
            el
        }
        Plan::Sheet { .. } => rune::el(),
        Plan::Overlay { body, sheets } => {
            let mut el = rune::el().w_full().h_full();
            el.push_child(draw(body, resource_dir, symbol_dir).w_full().h_full());
            for sheet in sheets {
                el.push_child(draw_sheet(sheet, resource_dir, symbol_dir).absolute(0.0, 0.0));
            }
            el
        }
    }
}

fn draw_sheet(plan: &Plan, resource_dir: &Path, symbol_dir: &Path) -> rune::El {
    let Plan::Sheet { fill, children } = plan else {
        return draw(plan, resource_dir, symbol_dir);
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
        panel.push_child(draw(child, resource_dir, symbol_dir));
    }
    scrim.push_child(panel);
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

fn image(name: &str, resource_dir: &Path) -> rune::El {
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
    let mut el = rune::el().size(44.0, 44.0).radius(8.0).fill(Color {
        r: 0.85,
        g: 0.85,
        b: 0.88,
        a: 1.0,
    });
    el.push_child(rune::text(name.to_string()).font(TextStyle::new(10.0, 600.0)));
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
