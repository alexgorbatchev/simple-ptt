use super::capture_region;
use objc2_foundation::{NSPoint, NSRect, NSSize};

fn rect(x: f64, y: f64, width: f64, height: f64) -> NSRect {
    NSRect::new(NSPoint::new(x, y), NSSize::new(width, height))
}

#[test]
fn capture_region_converts_appkit_coordinates_to_display_points() {
    let display = rect(0.0, 0.0, 1440.0, 900.0);
    let frame = rect(400.0, 580.0, 640.0, 240.0);
    assert_eq!(
        capture_region(frame, display).as_deref(),
        Some("360,40,720,320")
    );
}

#[test]
fn capture_region_trims_padding_where_it_crosses_the_display_edge() {
    let display = rect(0.0, 0.0, 1440.0, 900.0);
    let frame = rect(10.0, 640.0, 640.0, 240.0);
    assert_eq!(
        capture_region(frame, display).as_deref(),
        Some("0,0,690,300")
    );
    assert_eq!(
        capture_region(rect(1500.0, 640.0, 640.0, 240.0), display),
        None
    );
}
