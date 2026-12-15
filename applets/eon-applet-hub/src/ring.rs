use std::f32::consts::PI;

use cosmic::iced::mouse;
use cosmic::iced::{Color, Point, Rectangle};
use cosmic::widget::canvas::{self, Fill, Path, Style, fill};

use crate::telemetry::TelemetrySnapshot;

#[derive(Debug, Default)]
pub struct RingState {
    hovered: bool,
}

impl RingState {
    fn handle_event(
        &mut self,
        event: &canvas::Event,
        bounds: Rectangle,
        cursor: mouse::Cursor,
    ) -> bool {
        match event {
            canvas::Event::Mouse(mouse::Event::CursorLeft) => {
                self.hovered = false;
                false
            }
            canvas::Event::Mouse(
                mouse::Event::CursorEntered | mouse::Event::CursorMoved { .. },
            ) => {
                let is_over = cursor.is_over(bounds);
                if is_over && !self.hovered {
                    self.hovered = true;
                    true
                } else {
                    if !is_over {
                        self.hovered = false;
                    }
                    false
                }
            }
            _ => false,
        }
    }
}

#[derive(Debug, Clone)]
pub struct TelemetryRing<Message> {
    pub snapshot: TelemetrySnapshot,
    pub morph: f32,
    pub on_hover: Message,
}

impl<Message: Clone> canvas::Program<Message, cosmic::Theme, cosmic::Renderer>
    for TelemetryRing<Message>
{
    type State = RingState;

    fn update(
        &self,
        state: &mut Self::State,
        event: &canvas::Event,
        bounds: Rectangle,
        cursor: mouse::Cursor,
    ) -> Option<canvas::Action<Message>> {
        if state.handle_event(event, bounds, cursor) {
            Some(canvas::Action::publish(self.on_hover.clone()))
        } else {
            None
        }
    }

    fn draw(
        &self,
        _state: &Self::State,
        renderer: &cosmic::Renderer,
        theme: &cosmic::Theme,
        bounds: Rectangle,
        _cursor: mouse::Cursor,
    ) -> Vec<canvas::Geometry> {
        let mut frame = canvas::Frame::new(renderer, bounds.size());
        let side = bounds.width.min(bounds.height);
        let center = Point::new(bounds.width * 0.5, bounds.height * 0.5);
        let stroke_w = (side * 0.072).clamp(2.4, 3.4);
        let radius = (side * 0.5 - stroke_w * 0.5 - 1.5).max(5.0);
        let t = self.morph.clamp(0.0, 1.0);
        let accent: Color = theme.cosmic().accent_color().into();

        if t <= 0.001 {
            fill_solid_ring(&mut frame, center, radius, stroke_w, accent);
            return vec![frame.into_geometry()];
        }

        let cap_roundness = t;
        let cap_rad = ((stroke_w * 0.5) * cap_roundness) / radius;
        let zone_visual_gap = 0.16_f32 * t;
        let seg_visual_gap = 0.10_f32 * t;
        let ghost = Color::from_rgba(0.24, 0.30, 0.34, 0.55);

        // 1. Left 180 deg: Battery (6 o'clock PI/2 clockwise to 12 o'clock 3*PI/2).
        let (bat_c0, bat_c1) = visual_to_centerline(
            PI * 0.5 + zone_visual_gap * 0.5,
            PI * 1.5 - zone_visual_gap * 0.5,
            cap_rad,
        );
        let bat_span = (bat_c1 - bat_c0).max(0.05);

        let (bat_frac, bat_color) = match self.snapshot.battery_pct {
            Some(pct) => {
                let f = (f32::from(pct) / 100.0).clamp(0.0, 1.0);
                let col = if pct <= 15 && !self.snapshot.battery_charging {
                    Color::from_rgb8(0xFF, 0x45, 0x3A)
                } else if pct <= 30 && !self.snapshot.battery_charging {
                    Color::from_rgb8(0xFF, 0xB3, 0x40)
                } else {
                    Color::from_rgb8(0x4C, 0xD9, 0x64)
                };
                (f, col)
            }
            None => (1.0, Color::from_rgb8(0x4C, 0xD9, 0x64)),
        };

        let vis_bat_frac = lerp(1.0, bat_frac, t);
        let track_col = lerp_color(accent, ghost, t);
        let active_col = lerp_color(accent, bat_color, t);
        let track_w = lerp(stroke_w, stroke_w * 0.72, t);

        if vis_bat_frac < 0.995 {
            // Draw background track narrower so translucent ghost edges never halo active green/amber/red caps.
            fill_rounded_arc(
                &mut frame,
                center,
                radius,
                bat_c0,
                bat_c1,
                track_w,
                cap_roundness,
                track_col,
            );
        }
        if vis_bat_frac > 0.0 {
            fill_rounded_arc(
                &mut frame,
                center,
                radius,
                bat_c0,
                bat_c0 + bat_span * vis_bat_frac,
                stroke_w,
                cap_roundness,
                active_col,
            );
        }

        // 2. Top-right 90 deg (-PI/2 .. 0): 4 Internet strength segments.
        let net_segs = split_visual_segments::<4>(
            -PI * 0.5 + zone_visual_gap * 0.5,
            -zone_visual_gap * 0.5,
            seg_visual_gap,
            cap_rad,
        );
        let lit_bars = self.snapshot.net_bars();
        let cyan = Color::from_rgb8(0x37, 0xC7, 0xC9);

        for (idx, (c0, c1)) in net_segs.into_iter().enumerate() {
            let target_col = if (idx as u8) < lit_bars { cyan } else { ghost };
            let col = lerp_color(accent, target_col, t);
            fill_rounded_arc(
                &mut frame,
                center,
                radius,
                c0,
                c1,
                stroke_w,
                cap_roundness,
                col,
            );
        }

        // 3. Bottom-right 90 deg (0 .. PI/2): 3 Device/Privacy segments (BT, Camera, Mic).
        let dev_segs = split_visual_segments::<3>(
            zone_visual_gap * 0.5,
            PI * 0.5 - zone_visual_gap * 0.5,
            seg_visual_gap,
            cap_rad,
        );
        let olive_active = Color::from_rgb8(0xC2, 0xB8, 0x42);
        let olive_standby = Color::from_rgb8(0x7D, 0x82, 0x35);

        let dev_states = [
            if self.snapshot.bt_connected {
                Some(olive_active)
            } else if self.snapshot.bt_enabled {
                Some(olive_standby)
            } else {
                None
            },
            self.snapshot.cam_active.then_some(olive_active),
            self.snapshot.mic_active.then_some(olive_active),
        ];

        for ((c0, c1), dev_col) in dev_segs.into_iter().zip(dev_states) {
            let col = lerp_color(accent, dev_col.unwrap_or(ghost), t);
            fill_rounded_arc(
                &mut frame,
                center,
                radius,
                c0,
                c1,
                stroke_w,
                cap_roundness,
                col,
            );
        }

        vec![frame.into_geometry()]
    }
}

fn lerp(a: f32, b: f32, t: f32) -> f32 {
    a + (b - a) * t.clamp(0.0, 1.0)
}

fn lerp_color(a: Color, b: Color, t: f32) -> Color {
    let f = t.clamp(0.0, 1.0);
    if f <= 0.0 {
        return a;
    }
    if f >= 1.0 {
        return b;
    }
    Color {
        r: a.r + (b.r - a.r) * f,
        g: a.g + (b.g - a.g) * f,
        b: a.b + (b.b - a.b) * f,
        a: a.a + (b.a - a.a) * f,
    }
}

fn polar_point(center: Point, radius: f32, angle: f32) -> Point {
    let (sin, cos) = angle.sin_cos();
    Point::new(center.x + radius * cos, center.y + radius * sin)
}

fn visual_to_centerline(v0: f32, v1: f32, cap_rad: f32) -> (f32, f32) {
    let mid = (v0 + v1) * 0.5;
    let c0 = (v0 + cap_rad).min(mid);
    let c1 = (v1 - cap_rad).max(mid);
    (c0, c1)
}

fn split_visual_segments<const N: usize>(
    zone_v0: f32,
    zone_v1: f32,
    visual_gap: f32,
    cap_rad: f32,
) -> [(f32, f32); N] {
    let step = (zone_v1 - zone_v0) / (N.max(1) as f32);
    std::array::from_fn(|idx| {
        let v0 = zone_v0 + (idx as f32) * step + visual_gap * 0.5;
        let v1 = zone_v0 + ((idx + 1) as f32) * step - visual_gap * 0.5;
        visual_to_centerline(v0, v1, cap_rad)
    })
}

fn fill_solid_ring(
    frame: &mut canvas::Frame,
    center: Point,
    radius: f32,
    width: f32,
    color: Color,
) {
    const STEPS: usize = 96;
    let r_out = radius + width * 0.5;
    let r_in = (radius - width * 0.5).max(1.0);

    let path = Path::new(|builder| {
        builder.move_to(polar_point(center, r_out, 0.0));
        for i in 1..STEPS {
            let ang = (i as f32 / STEPS as f32) * (2.0 * PI);
            builder.line_to(polar_point(center, r_out, ang));
        }
        builder.close();

        builder.move_to(polar_point(center, r_in, 0.0));
        for i in 1..STEPS {
            let ang = (i as f32 / STEPS as f32) * (2.0 * PI);
            builder.line_to(polar_point(center, r_in, ang));
        }
        builder.close();
    });

    frame.fill(
        &path,
        Fill {
            style: Style::Solid(color),
            rule: fill::Rule::EvenOdd,
        },
    );
}

fn fill_rounded_arc(
    frame: &mut canvas::Frame,
    center: Point,
    radius: f32,
    start_rad: f32,
    end_rad: f32,
    width: f32,
    cap_roundness: f32,
    color: Color,
) {
    let half_w = width * 0.5;
    let cap_extent = half_w * cap_roundness.clamp(0.0, 1.0);
    let span = end_rad - start_rad;
    if span <= 0.005 {
        let dot_center = polar_point(center, radius, start_rad);
        let dot_r = cap_extent.max(1.0);
        let path = Path::new(|builder| {
            const DOT_STEPS: usize = 20;
            builder.move_to(polar_point(dot_center, dot_r, 0.0));
            for i in 1..DOT_STEPS {
                let ang = (i as f32 / DOT_STEPS as f32) * (2.0 * PI);
                builder.line_to(polar_point(dot_center, dot_r, ang));
            }
            builder.close();
        });
        frame.fill(&path, color);
        return;
    }

    let r_out = radius + half_w;
    let r_in = (radius - half_w).max(0.5);
    let arc_steps = ((span / 0.04).ceil() as usize).max(2);
    const CAP_STEPS: usize = 8;

    let end_cap_center = polar_point(center, radius, end_rad);
    let start_cap_center = polar_point(center, radius, start_rad);
    let (end_sin, end_cos) = end_rad.sin_cos();
    let (start_sin, start_cos) = start_rad.sin_cos();

    let path = Path::new(|builder| {
        builder.move_to(polar_point(center, r_out, start_rad));
        for i in 1..=arc_steps {
            let ang = start_rad + span * (i as f32 / arc_steps as f32);
            builder.line_to(polar_point(center, r_out, ang));
        }
        if cap_extent <= 0.01 {
            builder.line_to(polar_point(center, r_in, end_rad));
        } else {
            for i in 1..=CAP_STEPS {
                let theta = PI * (i as f32 / CAP_STEPS as f32);
                let (st, ct) = theta.sin_cos();
                let x = end_cap_center.x + end_cos * (half_w * ct) - end_sin * (cap_extent * st);
                let y = end_cap_center.y + end_sin * (half_w * ct) + end_cos * (cap_extent * st);
                builder.line_to(Point::new(x, y));
            }
        }
        for i in 1..=arc_steps {
            let ang = end_rad - span * (i as f32 / arc_steps as f32);
            builder.line_to(polar_point(center, r_in, ang));
        }
        if cap_extent > 0.01 {
            for i in 1..CAP_STEPS {
                let theta = PI * (i as f32 / CAP_STEPS as f32);
                let (st, ct) = theta.sin_cos();
                let x =
                    start_cap_center.x - start_cos * (half_w * ct) + start_sin * (cap_extent * st);
                let y =
                    start_cap_center.y - start_sin * (half_w * ct) - start_cos * (cap_extent * st);
                builder.line_to(Point::new(x, y));
            }
        }
        builder.close();
    });

    frame.fill(&path, color);
}

#[cfg(test)]
mod tests {
    use super::*;
    use cosmic::iced::Size;

    fn ring_bounds() -> Rectangle {
        Rectangle::new(Point::ORIGIN, Size::new(48.0, 48.0))
    }

    #[test]
    fn triggers_once_on_enter_and_retriggers_after_wayland_cursor_left() {
        let mut state = RingState::default();
        let bounds = ring_bounds();
        let inside = mouse::Cursor::Available(Point::new(24.0, 24.0));

        assert!(state.handle_event(
            &canvas::Event::Mouse(mouse::Event::CursorMoved {
                position: Point::new(24.0, 24.0),
            }),
            bounds,
            inside,
        ));
        assert!(!state.handle_event(
            &canvas::Event::Mouse(mouse::Event::CursorMoved {
                position: Point::new(25.0, 25.0),
            }),
            bounds,
            inside,
        ));
        // On Wayland, CursorLeft arrives with Cursor::Unavailable; state must still clear hover.
        assert!(!state.handle_event(
            &canvas::Event::Mouse(mouse::Event::CursorLeft),
            bounds,
            mouse::Cursor::Unavailable,
        ));
        assert!(state.handle_event(
            &canvas::Event::Mouse(mouse::Event::CursorEntered),
            bounds,
            inside,
        ));
    }

    #[test]
    fn resets_hover_when_cursor_moves_outside_bounds() {
        let mut state = RingState::default();
        let bounds = ring_bounds();
        let inside = mouse::Cursor::Available(Point::new(16.0, 16.0));
        let outside = mouse::Cursor::Available(Point::new(60.0, 60.0));

        assert!(state.handle_event(
            &canvas::Event::Mouse(mouse::Event::CursorEntered),
            bounds,
            inside,
        ));
        assert!(!state.handle_event(
            &canvas::Event::Mouse(mouse::Event::CursorMoved {
                position: Point::new(60.0, 60.0),
            }),
            bounds,
            outside,
        ));
        assert!(state.handle_event(
            &canvas::Event::Mouse(mouse::Event::CursorMoved {
                position: Point::new(20.0, 20.0),
            }),
            bounds,
            inside,
        ));
    }

    #[test]
    fn indicator_segments_never_overlap_across_panel_and_overflow_sizes() {
        for side in [48.0_f32, 37.0_f32] {
            let stroke_w = (side * 0.072).clamp(2.4, 3.4);
            let radius = (side * 0.5 - stroke_w * 0.5 - 1.5).max(5.0);
            assert!(radius + stroke_w * 0.5 <= side * 0.5 - 1.0);

            for t in [0.1_f32, 0.5_f32, 1.0_f32] {
                let cap_rad = ((stroke_w * 0.5) * t) / radius;
                let zone_gap = 0.16 * t;
                let seg_gap = 0.10 * t;
                let segs = split_visual_segments::<4>(
                    -PI * 0.5 + zone_gap * 0.5,
                    -zone_gap * 0.5,
                    seg_gap,
                    cap_rad,
                );
                for (c0, c1) in segs {
                    assert!(c1 > c0, "collapsed segment at side={side} t={t}: {c0}..{c1}");
                }
                for pair in segs.windows(2) {
                    let prev_visual_end = pair[0].1 + cap_rad;
                    let next_visual_start = pair[1].0 - cap_rad;
                    assert!(
                        next_visual_start > prev_visual_end,
                        "caps collided at side={side} t={t}"
                    );
                }
            }
        }
    }

    #[test]
    fn interpolates_colors_cleanly() {
        let a = Color::from_rgba(0.0, 0.4, 0.8, 1.0);
        let b = Color::from_rgba(1.0, 0.8, 0.2, 0.5);
        assert_eq!(lerp_color(a, b, 0.0), a);
        assert_eq!(lerp_color(a, b, 1.0), b);
        let mid = lerp_color(a, b, 0.5);
        assert!((mid.r - 0.5).abs() < 1e-6);
        assert!((mid.g - 0.6).abs() < 1e-6);
        assert!((mid.b - 0.5).abs() < 1e-6);
        assert!((mid.a - 0.75).abs() < 1e-6);
    }
}
