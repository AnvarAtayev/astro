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

  // Equator, a parallel, and a marked site. Back halves first, then Earth, then front halves.
  let c0 = (0, 0)
  parallel(0deg, center: c0, view-lat: view-lat, view-lon: view-lon, stroke: ink + 0.7pt, pass: "back")
  parallel(site-lat, center: c0, view-lat: view-lat, view-lon: view-lon, stroke: gold + 0.8pt, pass: "back")
  earth(center: c0, name: "")
  parallel(0deg, center: c0, view-lat: view-lat, view-lon: view-lon, stroke: ink + 0.7pt, pass: "front")
  parallel(site-lat, center: c0, view-lat: view-lat, view-lon: view-lon, stroke: gold + 0.8pt, pass: "front")
  let (sx, sy, depth) = sphere-point(site-lat, site-lon, center: c0, view-lat: view-lat, view-lon: view-lon)
  if depth > 0 {
    circle((sx, sy), radius: 0.055, fill: site-fill, stroke: none)
  }
  content((0, -1.45), text(fill: ink, size: 8pt)[Equator, 28.5° parallel, site])

  // Launch azimuths from 28.5°: 90° east, 45° northeast, 180° south.
  let r = 0.72
  let orbit-r = 0.86
  let azimuths = (
    (90deg, [Azimuth 90°]),
    (45deg, [Azimuth 45°]),
    (180deg, [Azimuth 180°]),
  )
  for (i, item) in azimuths.enumerate() {
    let (az, label) = item
    let c = (3.3 + i * 2.5, 0)
    launch-orbit(
      site-lat,
      site-lon,
      az,
      center: c,
      radius: orbit-r,
      planet-radius: r,
      view-lat: view-lat,
      view-lon: view-lon,
      stroke: orbit-stroke,
      pass: "back",
    )
    earth(center: c, radius: r, name: "")
    launch-orbit(
      site-lat,
      site-lon,
      az,
      center: c,
      radius: orbit-r,
      planet-radius: r,
      view-lat: view-lat,
      view-lon: view-lon,
      stroke: orbit-stroke,
      pass: "front",
    )
    let (px, py, pd) = sphere-point(
      site-lat,
      site-lon,
      center: c,
      radius: r,
      view-lat: view-lat,
      view-lon: view-lon,
    )
    if pd > 0 {
      circle((px, py), radius: 0.045, fill: site-fill, stroke: none)
    }
    content((c.at(0), -1.45), text(fill: ink, size: 8pt, label))
  }
})
