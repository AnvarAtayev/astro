#import "@preview/cetz:0.5.0"
#import cetz.draw: line

// Orthographic sphere helpers for CeTZ canvases.
// Body frame: x = cos(lat) cos(lon), y = cos(lat) sin(lon), z = sin(lat).
// Screen x increases east, screen y increases north, depth > 0 faces the camera.
// Curve points passed to `sphere-curve` are already in canvas units.

#let _segments = 144
#let _stroke-kind = type(black + 1pt)

#let _dot(a, b) = a.at(0) * b.at(0) + a.at(1) * b.at(1) + a.at(2) * b.at(2)

#let _cross(a, b) = (
  a.at(1) * b.at(2) - a.at(2) * b.at(1),
  a.at(2) * b.at(0) - a.at(0) * b.at(2),
  a.at(0) * b.at(1) - a.at(1) * b.at(0),
)

#let _unit(a) = {
  let n = calc.sqrt(_dot(a, a))
  if n == 0 { panic("sphere vector must be non-zero") }
  (a.at(0) / n, a.at(1) / n, a.at(2) / n)
}

#let _body-xyz(lat, lon) = (
  calc.cos(lat) * calc.cos(lon),
  calc.cos(lat) * calc.sin(lon),
  calc.sin(lat),
)

// Two unit vectors spanning the plane perpendicular to `axis`.
#let _plane-basis(axis) = {
  let n = _unit(axis)
  let helper = if calc.abs(n.at(2)) < 0.9 { (0, 0, 1) } else { (1, 0, 0) }
  let u = _unit(_cross(helper, n))
  let v = _cross(n, u)
  (u, v)
}

#let _project-xyz(x, y, z, center: (0, 0), view-lat: 20deg, view-lon: 0deg) = {
  let xr = x * calc.cos(view-lon) + y * calc.sin(view-lon)
  let yr = -x * calc.sin(view-lon) + y * calc.cos(view-lon)
  let sx = center.at(0) + yr
  let sy = center.at(1) + (-xr * calc.sin(view-lat) + z * calc.cos(view-lat))
  let depth = xr * calc.cos(view-lat) + z * calc.sin(view-lat)
  (sx, sy, depth)
}

/// Project a body-frame point. `(x, y, z)` is scaled by `radius`.
/// Returns `(screen-x, screen-y, depth)`.
#let sphere-xyz(
  x,
  y,
  z,
  center: (0, 0),
  radius: 1,
  view-lat: 20deg,
  view-lon: 0deg,
) = {
  _project-xyz(
    radius * x,
    radius * y,
    radius * z,
    center: center,
    view-lat: view-lat,
    view-lon: view-lon,
  )
}

/// Project a geographic point on a sphere of the given radius.
/// Returns `(screen-x, screen-y, depth)`.
#let sphere-point(
  lat,
  lon,
  center: (0, 0),
  radius: 1,
  view-lat: 20deg,
  view-lon: 0deg,
) = {
  let (x, y, z) = _body-xyz(lat, lon)
  sphere-xyz(
    x, y, z,
    center: center,
    radius: radius,
    view-lat: view-lat,
    view-lon: view-lon,
  )
}

/// Unit tangent on the sphere. `azimuth` is measured clockwise from north.
#let surface-direction(lat, lon, azimuth) = {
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
#let _split-closed(eval, n) = {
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

// Split an open sampled curve. `eval(t)` is defined for t in [0, 1].
#let _split-open(eval, n) = {
  let samples = range(n + 1).map(i => eval(i / n))

  let collect(want-hidden) = {
    let lines = ()
    let current = ()
    for i in range(n + 1) {
      let sample = samples.at(i)
      let wanted = sample.hidden == want-hidden
      if wanted {
        if current.len() == 0 and i > 0 and samples.at(i - 1).hidden != sample.hidden {
          let cross = eval(_boundary-t(eval, (i - 1) / n, i / n, samples.at(i - 1).hidden))
          current.push(_xy(cross))
        }
        current.push(_xy(sample))
      } else if current.len() > 0 {
        let cross = eval(_boundary-t(eval, (i - 1) / n, i / n, samples.at(i - 1).hidden))
        current.push(_xy(cross))
        if current.len() >= 2 { lines.push(current) }
        current = ()
      }
    }
    if current.len() >= 2 { lines.push(current) }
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

#let _hidden(hide, sx, sy, depth, center, planet-radius) = {
  if hide == none {
    false
  } else if hide == "orbit" {
    let dx = sx - center.at(0)
    let dy = sy - center.at(1)
    depth < 0 and calc.sqrt(dx * dx + dy * dy) < planet-radius
  } else if type(hide) == function {
    hide(sx, sy, depth)
  } else {
    depth < 0
  }
}

/// Draw a parametric curve in the body frame.
/// `point-at(t)` returns `(x, y, z)` in canvas units for `t` in `[0, 1]`.
/// `hide` is `auto` for the far side of the sphere, `"orbit"` for a path
/// hidden only while it is behind the planet disk, `none` to draw every point,
/// or a function `(screen-x, screen-y, depth) => bool`.
/// Call inside `cetz.canvas`. Draw `pass: "back"`, then the planet, then `pass: "front"`.
#let sphere-curve(
  point-at,
  closed: false,
  samples: _segments,
  center: (0, 0),
  view-lat: 20deg,
  view-lon: 0deg,
  stroke: black + 0.8pt,
  back-stroke: auto,
  pass: "both",
  hide: auto,
  planet-radius: 1,
) = {
  let eval(t) = {
    let (x, y, z) = point-at(t)
    let (sx, sy, depth) = _project-xyz(
      x, y, z,
      center: center,
      view-lat: view-lat,
      view-lon: view-lon,
    )
    (x: sx, y: sy, hidden: _hidden(hide, sx, sy, depth, center, planet-radius))
  }
  let parts = if closed { _split-closed(eval, samples) } else { _split-open(eval, samples) }
  _draw-passes(parts, pass, stroke, _resolve-back-stroke(stroke, back-stroke))
}

/// Draw a small circle: points at angular distance `angle` from `axis`.
/// Call inside `cetz.canvas`. Draw `pass: "back"`, then the planet, then `pass: "front"`.
#let small-circle(
  axis,
  angle,
  center: (0, 0),
  radius: 1,
  view-lat: 20deg,
  view-lon: 0deg,
  stroke: black + 0.8pt,
  back-stroke: auto,
  pass: "both",
) = {
  let k = _unit(axis)
  let (u, v) = _plane-basis(k)
  let c = calc.cos(angle)
  let s = calc.sin(angle)
  sphere-curve(
    t => {
      let th = t * 360deg
      let ct = calc.cos(th)
      let st = calc.sin(th)
      (
        radius * (c * k.at(0) + s * (ct * u.at(0) + st * v.at(0))),
        radius * (c * k.at(1) + s * (ct * u.at(1) + st * v.at(1))),
        radius * (c * k.at(2) + s * (ct * u.at(2) + st * v.at(2))),
      )
    },
    closed: true,
    center: center,
    view-lat: view-lat,
    view-lon: view-lon,
    stroke: stroke,
    back-stroke: back-stroke,
    pass: pass,
  )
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
  small-circle(
    (0, 0, 1),
    90deg - lat,
    center: center,
    radius: radius,
    view-lat: view-lat,
    view-lon: view-lon,
    stroke: stroke,
    back-stroke: back-stroke,
    pass: pass,
  )
}

/// Draw a meridian arc from `start` to `stop`.
/// Call inside `cetz.canvas`. Draw `pass: "back"`, then the planet, then `pass: "front"`.
#let meridian(
  lon,
  start: -90deg,
  stop: 90deg,
  center: (0, 0),
  radius: 1,
  view-lat: 20deg,
  view-lon: 0deg,
  stroke: black + 0.8pt,
  back-stroke: auto,
  pass: "both",
) = {
  sphere-curve(
    t => {
      let lat = start + (stop - start) * t
      (
        radius * calc.cos(lat) * calc.cos(lon),
        radius * calc.cos(lat) * calc.sin(lon),
        radius * calc.sin(lat),
      )
    },
    closed: false,
    center: center,
    view-lat: view-lat,
    view-lon: view-lon,
    stroke: stroke,
    back-stroke: back-stroke,
    pass: pass,
  )
}

/// Draw the circular orbit whose plane is perpendicular to `normal`.
/// `radius` is the orbit radius. `planet-radius` is the radius of the occulting body.
/// Call inside `cetz.canvas`. Draw `pass: "back"`, then the planet, then `pass: "front"`.
#let circular-orbit(
  normal,
  center: (0, 0),
  radius: 1.2,
  planet-radius: 1,
  view-lat: 20deg,
  view-lon: 0deg,
  stroke: black + 0.9pt,
  back-stroke: auto,
  pass: "both",
) = {
  let (u, v) = _plane-basis(normal)
  sphere-curve(
    t => {
      let th = t * 360deg
      let ct = calc.cos(th)
      let st = calc.sin(th)
      (
        radius * (ct * u.at(0) + st * v.at(0)),
        radius * (ct * u.at(1) + st * v.at(1)),
        radius * (ct * u.at(2) + st * v.at(2)),
      )
    },
    closed: true,
    center: center,
    view-lat: view-lat,
    view-lon: view-lon,
    stroke: stroke,
    back-stroke: back-stroke,
    pass: pass,
    hide: "orbit",
    planet-radius: planet-radius,
  )
}

/// Draw the circular orbit reached by leaving `(lat, lon)` on `azimuth`.
/// This is `circular-orbit` in the plane spanned by the site radius and the launch heading.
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
  let tangent = surface-direction(lat, lon, azimuth)
  circular-orbit(
    _cross(radial, tangent),
    center: center,
    radius: radius,
    planet-radius: planet-radius,
    view-lat: view-lat,
    view-lon: view-lon,
    stroke: stroke,
    back-stroke: back-stroke,
    pass: pass,
  )
}
