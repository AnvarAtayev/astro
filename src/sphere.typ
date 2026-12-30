#import "@preview/cetz:0.5.0"
#import cetz.draw: line

// Orthographic sphere helpers for CeTZ canvases.
// Body frame: x = cos(lat) cos(lon), y = cos(lat) sin(lon), z = sin(lat).
// Screen x increases east, screen y increases north, depth > 0 faces the camera.

#let _segments = 144
#let _stroke-kind = type(black + 1pt)

#let _body-xyz(lat, lon) = (
  calc.cos(lat) * calc.cos(lon),
  calc.cos(lat) * calc.sin(lon),
  calc.sin(lat),
)

#let _project-xyz(x, y, z, center: (0, 0), view-lat: 20deg, view-lon: 0deg) = {
  let xr = x * calc.cos(view-lon) + y * calc.sin(view-lon)
  let yr = -x * calc.sin(view-lon) + y * calc.cos(view-lon)
  let sx = center.at(0) + yr
  let sy = center.at(1) + (-xr * calc.sin(view-lat) + z * calc.cos(view-lat))
  let depth = xr * calc.cos(view-lat) + z * calc.sin(view-lat)
  (sx, sy, depth)
}

/// Project a geographic point on a sphere of the given radius.
/// Returns `(x, y, depth)` in canvas coordinates.
#let sphere-point(
  lat,
  lon,
  center: (0, 0),
  radius: 1,
  view-lat: 20deg,
  view-lon: 0deg,
) = {
  let (x, y, z) = _body-xyz(lat, lon)
  _project-xyz(
    radius * x,
    radius * y,
    radius * z,
    center: center,
    view-lat: view-lat,
    view-lon: view-lon,
  )
}

/// Unit launch vector in the body frame.
/// `azimuth` is measured clockwise from north.
#let launch-direction(lat, lon, azimuth) = {
  let north = (
    -calc.sin(lat) * calc.cos(lon),
    -calc.sin(lat) * calc.sin(lon),
    calc.cos(lat),
  )
  let east = (-calc.sin(lon), calc.cos(lon), 0)
  let ca = calc.cos(azimuth)
  let sa = calc.sin(azimuth)
  (
    ca * north.at(0) + sa * east.at(0),
    ca * north.at(1) + sa * east.at(1),
    ca * north.at(2) + sa * east.at(2),
  )
}

#let _lighten-paint(paint) = {
  if type(paint) == color { paint.lighten(45%) } else { paint }
}

#let _auto-back-stroke(st) = {
  if st == none {
    none
  } else if type(st) == _stroke-kind {
    (
      paint: _lighten-paint(st.paint),
      thickness: st.thickness,
      dash: "dashed",
    )
  } else if type(st) == color {
    (paint: st.lighten(45%), thickness: 1pt, dash: "dashed")
  } else if type(st) == dictionary {
    (
      paint: _lighten-paint(st.at("paint", default: black)),
      thickness: st.at("thickness", default: 1pt),
      dash: "dashed",
    )
  } else if type(st) == length {
    (paint: black.lighten(45%), thickness: st, dash: "dashed")
  } else {
    (paint: luma(55%), thickness: 0.8pt, dash: "dashed")
  }
}

#let _resolve-back-stroke(st, back-stroke) = {
  if back-stroke == none { none }
  else if back-stroke == auto { _auto-back-stroke(st) }
  else { back-stroke }
}

#let _draw-polylines(polylines, st) = {
  if st == none { return }
  for pts in polylines {
    if pts.len() >= 2 {
      line(..pts, stroke: st)
    }
  }
}

#let _lerp(a, b, t) = a + (b - a) * t

#let _boundary-t(eval, t0, t1, hidden0) = {
  let lo = t0
  let hi = t1
  for _ in range(16) {
    let mid = (lo + hi) / 2
    if eval(mid).hidden == hidden0 {
      lo = mid
    } else {
      hi = mid
    }
  }
  (lo + hi) / 2
}

#let _xy(sample) = (sample.x, sample.y)

#let _closed-polyline(samples) = {
  let pts = samples.map(_xy)
  pts.push(_xy(samples.first()))
  pts
}

// Split a closed sampled curve into front and back polylines.
// `eval(t)` returns `(x:, y:, hidden:)` for t in [0, 1).
#let _split-curve(eval, n) = {
  let samples = range(n).map(i => eval(i / n))
  let hidden-flags = samples.map(s => s.hidden)

  let collect(want-hidden) = {
    let wanted = hidden-flags.map(h => h == want-hidden)
    if wanted.all(v => v) {
      return (_closed-polyline(samples),)
    }
    if wanted.all(v => not v) {
      return ()
    }

    let start = 0
    for i in range(n) {
      let prev = calc.rem(i - 1 + n, n)
      if wanted.at(i) and not wanted.at(prev) {
        start = i
        break
      }
    }

    let lines = ()
    let current = ()
    let prev-start = calc.rem(start - 1 + n, n)
    let t-prev = prev-start / n
    let t-start = if start == 0 { 1.0 } else { start / n }
    let cross0 = eval(_boundary-t(eval, t-prev, t-start, samples.at(prev-start).hidden))
    current.push(_xy(cross0))

    for k in range(n) {
      let i = calc.rem(start + k, n)
      let sample = samples.at(i)
      if wanted.at(i) {
        current.push(_xy(sample))
        let next = calc.rem(i + 1, n)
        if not wanted.at(next) {
          let t-i = i / n
          let t-next = if next == 0 { 1.0 } else { next / n }
          let cross = eval(_boundary-t(eval, t-i, t-next, sample.hidden))
          current.push(_xy(cross))
          if current.len() >= 2 { lines.push(current) }
          current = ()
        }
      }
    }
    lines
  }

  (front: collect(false), back: collect(true))
}

#let _draw-passes(parts, pass, st, back-st) = {
  if pass == "back" or pass == "both" {
    _draw-polylines(parts.back, back-st)
  }
  if pass == "front" or pass == "both" {
    _draw-polylines(parts.front, st)
  }
}

/// Draw a circle of constant latitude.
/// Call inside `cetz.canvas`. Draw `pass: "back"`, then the planet, then `pass: "front"`.
#let parallel(
  lat,
  center: (0, 0),
  radius: 1,
  view-lat: 20deg,
  view-lon: 0deg,
  stroke: black + 0.8pt,
  back-stroke: auto,
  pass: "both",
) = {
  let eval(t) = {
    let (sx, sy, depth) = sphere-point(
      lat,
      t * 360deg,
      center: center,
      radius: radius,
      view-lat: view-lat,
      view-lon: view-lon,
    )
    (x: sx, y: sy, hidden: depth < 0)
  }
  let parts = _split-curve(eval, _segments)
  _draw-passes(parts, pass, stroke, _resolve-back-stroke(stroke, back-stroke))
}

/// Draw the circular orbit reached by a launch from `(lat, lon)` on `azimuth`.
/// Call inside `cetz.canvas`. Draw `pass: "back"`, then the planet, then `pass: "front"`.
#let launch-orbit(
  lat,
  lon,
  azimuth,
  center: (0, 0),
  radius: 1.2,
  planet-radius: 1,
  view-lat: 20deg,
  view-lon: 0deg,
  stroke: black + 0.9pt,
  back-stroke: auto,
  pass: "both",
) = {
  let radial = _body-xyz(lat, lon)
  let tangent = launch-direction(lat, lon, azimuth)
  let eval(t) = {
    let theta = t * 360deg
    let ct = calc.cos(theta)
    let st = calc.sin(theta)
    let x = radius * (ct * radial.at(0) + st * tangent.at(0))
    let y = radius * (ct * radial.at(1) + st * tangent.at(1))
    let z = radius * (ct * radial.at(2) + st * tangent.at(2))
    let (sx, sy, depth) = _project-xyz(
      x, y, z,
      center: center,
      view-lat: view-lat,
      view-lon: view-lon,
    )
    let dx = sx - center.at(0)
    let dy = sy - center.at(1)
    let rho = calc.sqrt(dx * dx + dy * dy)
    (x: sx, y: sy, hidden: depth < 0 and rho < planet-radius)
  }
  let parts = _split-curve(eval, _segments)
  _draw-passes(parts, pass, stroke, _resolve-back-stroke(stroke, back-stroke))
}
