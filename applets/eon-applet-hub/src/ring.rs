use std::f32::consts::PI;

use cosmic::iced::{Color, Point, Radians, Rectangle};
use cosmic::iced::mouse;
use cosmic::widget::canvas::{self, LineCap, Path, Stroke};

use crate::telemetry::TelemetrySnapshot;

#[derive(Debug, Clone)]
pub struct TelemetryRing {
    pub snapshot: TelemetrySnapshot,
}

impl<Message> canvas::Program<Message, cosmic::Theme, cosmic::Renderer> for TelemetryRing {
    type State = ();

    fn draw(
        &self,
        _state: &Self::State,
        renderer: &cosmic::Renderer,
        _theme: &cosmic::Theme,
        bounds: Rectangle,
        _cursor: mouse::Cursor,
    ) -> Vec<canvas::Geometry> {
        let mut frame = canvas::Frame::new(renderer, bounds.size());
        let side = bounds.width.min(bounds.height);
        let center = Point::new(bounds.width * 0.5, bounds.height * 0.5);
        let radius = (side * 0.5 - 3.0).max(6.0);
        let stroke_w = (side * 0.075).clamp(2.4, 3.6);

        let zone_pad = 0.14_f32;
        let seg_gap = 0.085_f32;
        let ghost = Color::from_rgba(0.24, 0.30, 0.34, 0.55);

        // 1. Left 180 deg: Battery (6 o'clock PI/2 clockwise to 12 o'clock 3*PI/2).
        let bat_start = PI * 0.5 + zone_pad;
        let bat_end = PI * 1.5 - zone_pad;
        let bat_span = (bat_end - bat_start).max(0.1);

        stroke_arc(&mut frame, center, radius, bat_start, bat_end, stroke_w, ghost);

        let (bat_frac, bat_color) = match self.snapshot.battery_pct {
            Some(pct) => {
                let f = (f32::from(pct) / 100.0).clamp(0.06, 1.0);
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

        stroke_arc(
            &mut frame,
            center,
            radius,
            bat_start,
            bat_start + bat_span * bat_frac,
            stroke_w,
            bat_color,
        );

        // 2. Top-right 90 deg (-PI/2 .. 0): 4 Internet strength segments.
        let net_start = -PI * 0.5 + zone_pad;
        let net_end = -zone_pad;
        let net_seg_step = (net_end - net_start) / 4.0;
        let lit_bars = self.snapshot.net_bars();
        let cyan = Color::from_rgb8(0x37, 0xC7, 0xC9);

        for idx in 0..4u8 {
            let s0 = net_start + f32::from(idx) * net_seg_step + seg_gap * 0.5;
            let s1 = net_start + f32::from(idx + 1) * net_seg_step - seg_gap * 0.5;
            let col = if idx < lit_bars { cyan } else { ghost };
            stroke_arc(&mut frame, center, radius, s0, s1, stroke_w, col);
        }

        // 3. Bottom-right 90 deg (0 .. PI/2): 3 Device/Privacy segments (BT, Camera, Mic).
        let dev_start = zone_pad;
        let dev_end = PI * 0.5 - zone_pad;
        let dev_seg_step = (dev_end - dev_start) / 3.0;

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

        for (idx, active_col) in dev_states.into_iter().enumerate() {
            let s0 = dev_start + (idx as f32) * dev_seg_step + seg_gap * 0.5;
            let s1 = dev_start + ((idx + 1) as f32) * dev_seg_step - seg_gap * 0.5;
            stroke_arc(
                &mut frame,
                center,
                radius,
                s0,
                s1,
                stroke_w,
                active_col.unwrap_or(ghost),
            );
        }

        vec![frame.into_geometry()]
    }
}

fn stroke_arc(
    frame: &mut canvas::Frame,
    center: Point,
    radius: f32,
    start_rad: f32,
    end_rad: f32,
    width: f32,
    color: Color,
) {
    if end_rad <= start_rad + 0.01 {
        return;
    }
    let path = Path::new(|builder| {
        builder.arc(canvas::path::Arc {
            center,
            radius,
            start_angle: Radians(start_rad),
            end_angle: Radians(end_rad),
        });
    });
    frame.stroke(
        &path,
        Stroke::default()
            .with_color(color)
            .with_width(width)
            .with_line_cap(LineCap::Round),
    );
}
