#import "@preview/cetz:0.5.0"
#import cetz.draw: *
#import "../src/bodies.typ": *

#set page(width: auto, height: auto, fill: rgb("#050510"), margin: 20pt)

#cetz.canvas(length: 32pt, {
  let ink = rgb("#e8eefc")
  let gold = rgb("#fbbf24")
  let site-fill = rgb("#f97316")
  let orbit-stroke = rgb("#f8fafc") + 0.95pt
  let view-lat = 20deg
  let view-lon = 0deg
  let site-lat = 28.5deg
  let site-lon = 0deg

  // Shared overlays: a parallel is a small circle about the pole, and a meridian is an arc.
  let c0 = (0, 0)
  parallel(0deg, center: c0, view-lat: view-lat, view-lon: view-lon, stroke: ink + 0.7pt, pass: "back")
  parallel(site-lat, center: c0, view-lat: view-lat, view-lon: view-lon, stroke: gold + 0.8pt, pass: "back")
  meridian(site-lon, center: c0, view-lat: view-lat, view-lon: view-lon, stroke: ink + 0.6pt, pass: "back")
  earth(center: c0, name: "")
  parallel(0deg, center: c0, view-lat: view-lat, view-lon: view-lon, stroke: ink + 0.7pt, pass: "front")
  parallel(site-lat, center: c0, view-lat: view-lat, view-lon: view-lon, stroke: gold + 0.8pt, pass: "front")
  meridian(site-lon, center: c0, view-lat: view-lat, view-lon: view-lon, stroke: ink + 0.6pt, pass: "front")
  let (sx, sy, depth) = sphere-point(site-lat, site-lon, center: c0, view-lat: view-lat, view-lon: view-lon)
  if depth > 0 {
    circle((sx, sy), radius: 0.055, fill: site-fill, stroke: none)
  }
  content((0, -1.45), text(fill: ink, size: 8pt)[Parallel, meridian, site])

  // circular-orbit takes the plane normal. launch-orbit builds that normal from a site and heading.
  let r = 0.72
  let orbit-r = 0.86
  let cases = (
    ((0, 0, 1), [Equatorial]),
    ((0.35, 0, 1), [Inclined]),
    ((1, 0, 0), [Polar]),
  )
  for (i, item) in cases.enumerate() {
    let (normal, label) = item
    let c = (3.3 + i * 2.5, 0)
    circular-orbit(
      normal,
      center: c,
      radius: orbit-r,
      planet-radius: r,
      view-lat: view-lat,
      view-lon: view-lon,
      stroke: orbit-stroke,
      pass: "back",
    )
    earth(center: c, radius: r, name: "")
    circular-orbit(
      normal,
      center: c,
      radius: orbit-r,
      planet-radius: r,
      view-lat: view-lat,
      view-lon: view-lon,
      stroke: orbit-stroke,
      pass: "front",
    )
    content((c.at(0), -1.45), text(fill: ink, size: 8pt, label))
  }

  let launch-center = (10.8, 0)
  launch-orbit(
    site-lat,
    site-lon,
    45deg,
    center: launch-center,
    radius: orbit-r,
    planet-radius: r,
    view-lat: view-lat,
    view-lon: view-lon,
    stroke: gold + 0.95pt,
    pass: "back",
  )
  earth(center: launch-center, radius: r, name: "")
  launch-orbit(
    site-lat,
    site-lon,
    45deg,
    center: launch-center,
    radius: orbit-r,
    planet-radius: r,
    view-lat: view-lat,
    view-lon: view-lon,
    stroke: gold + 0.95pt,
    pass: "front",
  )
  let heading = surface-direction(site-lat, site-lon, 45deg)
  let site = sphere-point(
    site-lat,
    site-lon,
    center: launch-center,
    radius: r,
    view-lat: view-lat,
    view-lon: view-lon,
  )
  let tip = sphere-xyz(
    calc.cos(site-lat) * calc.cos(site-lon) + 0.28 * heading.at(0),
    calc.cos(site-lat) * calc.sin(site-lon) + 0.28 * heading.at(1),
    calc.sin(site-lat) + 0.28 * heading.at(2),
    center: launch-center,
    radius: r,
    view-lat: view-lat,
    view-lon: view-lon,
  )
  if site.at(2) > 0 {
    circle((site.at(0), site.at(1)), radius: 0.045, fill: site-fill, stroke: none)
    line(
      (site.at(0), site.at(1)),
      (tip.at(0), tip.at(1)),
      stroke: gold + 0.8pt,
      mark: (end: ">", fill: gold, scale: 0.45),
    )
  }
  content((launch-center.at(0), -1.45), text(fill: ink, size: 8pt)[Launch, 45°])
})
