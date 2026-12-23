///|
fn parse_kml_coords(raw : String) -> Array[VecPoint] {
  let pts : Array[VecPoint] = []
  let tokens : Array[String] = []
  let buf = StringBuilder()
  for ch in raw {
    if ch == ' ' || ch == '\t' || ch == '\n' || ch == '\r' {
      let s = buf.to_string()
      if s != "" {
        tokens.push(s)
        buf.reset()
      }
    } else {
      buf.write_char(ch)
    }
  }
  let tail = buf.to_string()
  if tail != "" {
    tokens.push(tail)
  }
  for i = 0; i < tokens.length(); i = i + 1 {
    let parts : Array[String] = []
    for part in tokens[i].split(",") {
      parts.push(part.to_owned())
    }
    if parts.length() >= 2 {
      match (parse_opt_double(parts[0]), parse_opt_double(parts[1])) {
        (Some(lon), Some(lat)) => {
          let z = if parts.length() >= 3 {
            parse_opt_double(parts[2])
          } else {
            None
          }
          pts.push({ x: lon, y: lat, z, })
        }
        _ => ()
      }
    }
  }
  pts
}

///|
fn parse_kml_polygon(body : String) -> Array[Array[VecPoint]] {
  let rings : Array[Array[VecPoint]] = []
  let outers = find_xml_elements(body, "outerBoundaryIs")
  for i = 0; i < outers.length(); i = i + 1 {
    let coords = find_xml_elements(outers[i].1, "coordinates")
    for k = 0; k < coords.length(); k = k + 1 {
      let ring = parse_kml_coords(coords[k].1)
      if ring.length() >= 3 {
        rings.push(ring)
      }
    }
  }
  let inners = find_xml_elements(body, "innerBoundaryIs")
  for i = 0; i < inners.length(); i = i + 1 {
    let coords = find_xml_elements(inners[i].1, "coordinates")
    for k = 0; k < coords.length(); k = k + 1 {
      let ring = parse_kml_coords(coords[k].1)
      if ring.length() >= 3 {
        rings.push(ring)
      }
    }
  }
  // Fallback if <LinearRing> was placed directly inside <Polygon>
  if rings.length() == 0 {
    let coords = find_xml_elements(body, "coordinates")
    for k = 0; k < coords.length(); k = k + 1 {
      let ring = parse_kml_coords(coords[k].1)
      if ring.length() >= 3 {
        rings.push(ring)
      }
    }
  }
  rings
}

///|
fn extract_kml_geometries(
  body : String,
  base_name : String,
  out : Array[VecFeature],
) -> Unit {
  let polys = find_xml_elements(body, "Polygon")
  let lines = find_xml_elements(body, "LineString")
  let points = find_xml_elements(body, "Point")

  if polys.length() == 1 && lines.length() == 0 && points.length() == 0 {
    let rings = parse_kml_polygon(polys[0].1)
    if rings.length() > 0 {
      out.push({
        name: base_name,
        kind: "kml_polygon",
        geometry: Polygon(rings),
      })
    }
    return
  }
  if polys.length() > 1 && lines.length() == 0 && points.length() == 0 {
    let mp : Array[Array[Array[VecPoint]]] = []
    for i = 0; i < polys.length(); i = i + 1 {
      let rings = parse_kml_polygon(polys[i].1)
      if rings.length() > 0 {
        mp.push(rings)
      }
    }
    if mp.length() > 0 {
      out.push({
        name: base_name,
        kind: "kml_multipolygon",
        geometry: MultiPolygon(mp),
      })
    }
    return
  }
  if lines.length() == 1 && polys.length() == 0 && points.length() == 0 {
    let cs = find_xml_elements(lines[0].1, "coordinates")
    if cs.length() > 0 {
      let pts = parse_kml_coords(cs[0].1)
      if pts.length() > 0 {
        out.push({
          name: base_name,
          kind: "kml_line",
          geometry: LineString(pts),
        })
      }
    }
    return
  }
  if lines.length() > 1 && polys.length() == 0 && points.length() == 0 {
    let ml : Array[Array[VecPoint]] = []
    for i = 0; i < lines.length(); i = i + 1 {
      let cs = find_xml_elements(lines[i].1, "coordinates")
      if cs.length() > 0 {
        let pts = parse_kml_coords(cs[0].1)
        if pts.length() > 0 {
          ml.push(pts)
        }
      }
    }
    if ml.length() > 0 {
      out.push({
        name: base_name,
        kind: "kml_multiline",
        geometry: MultiLineString(ml),
      })
    }
    return
  }
  if points.length() == 1 && polys.length() == 0 && lines.length() == 0 {
    let cs = find_xml_elements(points[0].1, "coordinates")
    if cs.length() > 0 {
      let pts = parse_kml_coords(cs[0].1)
      if pts.length() > 0 {
        out.push({
          name: base_name,
          kind: "kml_point",
          geometry: Point(pts[0]),
        })
      }
    }
    return
  }

  // Mixed MultiGeometry: emit each sub-geometry as its own feature
  for i = 0; i < polys.length(); i = i + 1 {
    let rings = parse_kml_polygon(polys[i].1)
    if rings.length() > 0 {
      out.push({
        name: base_name,
        kind: "kml_polygon",
        geometry: Polygon(rings),
      })
    }
  }
  for i = 0; i < lines.length(); i = i + 1 {
    let cs = find_xml_elements(lines[i].1, "coordinates")
    if cs.length() > 0 {
      let pts = parse_kml_coords(cs[0].1)
      if pts.length() > 0 {
        out.push({
          name: base_name,
          kind: "kml_line",
          geometry: LineString(pts),
        })
      }
    }
  }
  for i = 0; i < points.length(); i = i + 1 {
    let cs = find_xml_elements(points[i].1, "coordinates")
    if cs.length() > 0 {
      let pts = parse_kml_coords(cs[0].1)
      if pts.length() > 0 {
        out.push({
          name: base_name,
          kind: "kml_point",
          geometry: Point(pts[0]),
        })
      }
    }
  }
}

///|
/// Parse an OGC KML 2.2 XML document (`<Placemark>`, `<Point>`, `<LineString>`, `<Polygon>`, `<MultiGeometry>`).
pub fn parse_kml(xml : String) -> VectorDataset raise @types.ProjError {
  if find_sub(ascii_lower(xml), "<kml", 0) < 0 {
    raise @types.ProjError::ParseError(
      "not a valid KML XML document (missing <kml>)",
    )
  }
  let features : Array[VecFeature] = []
  let placemarks = find_xml_elements(xml, "Placemark")
  if placemarks.length() > 0 {
    for i = 0; i < placemarks.length(); i = i + 1 {
      let body = placemarks[i].1
      let name = match first_child_text(body, "name") {
        Some(n) => n
        None => "Placemark #\{i + 1}"
      }
      extract_kml_geometries(body, name, features)
    }
  } else {
    extract_kml_geometries(xml, "KML Geometry", features)
  }
  if features.length() == 0 {
    raise @types.ProjError::ParseError(
      "KML document contains no readable geometries",
    )
  }
  { format: "KML", crs_hint: "EPSG:4326", features, }
}

///|
fn format_kml_coords(pts : Array[VecPoint]) -> String {
  let buf = StringBuilder()
  for i = 0; i < pts.length(); i = i + 1 {
    if i > 0 {
      buf.write_string(" ")
    }
    let p = pts[i]
    match p.z {
      Some(z) => buf.write_string("\{p.x},\{p.y},\{z}")
      None => buf.write_string("\{p.x},\{p.y},0")
    }
  }
  buf.to_string()
}

///|
fn write_kml_polygon(
  buf : StringBuilder,
  rings : Array[Array[VecPoint]],
) -> Unit {
  if rings.length() == 0 {
    return
  }
  buf.write_string("      <Polygon>\n")
  buf.write_string("        <outerBoundaryIs><LinearRing><coordinates>")
  buf.write_string(format_kml_coords(rings[0]))
  buf.write_string("</coordinates></LinearRing></outerBoundaryIs>\n")
  for i = 1; i < rings.length(); i = i + 1 {
    buf.write_string("        <innerBoundaryIs><LinearRing><coordinates>")
    buf.write_string(format_kml_coords(rings[i]))
    buf.write_string("</coordinates></LinearRing></innerBoundaryIs>\n")
  }
  buf.write_string("      </Polygon>\n")
}

///|
/// Export a geographic `VectorDataset` as an OGC KML 2.2 XML document.
pub fn VectorDataset::to_kml_string(self : VectorDataset) -> String {
  let buf = StringBuilder()
  buf.write_string("<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n")
  buf.write_string("<kml xmlns=\"http://www.opengis.net/kml/2.2\">\n")
  buf.write_string("  <Document>\n    <name>moonproj Export</name>\n")
  for i = 0; i < self.features.length(); i = i + 1 {
    let f = self.features[i]
    buf.write_string(
      "    <Placemark>\n      <name>\{escape_xml(f.name)}</name>\n",
    )
    match f.geometry {
      Point(p) =>
        buf.write_string(
          "      <Point><coordinates>\{format_kml_coords([p])}</coordinates></Point>\n",
        )
      MultiPoint(ps) => {
        buf.write_string("      <MultiGeometry>\n")
        for j = 0; j < ps.length(); j = j + 1 {
          buf.write_string(
            "        <Point><coordinates>\{format_kml_coords([ps[j]])}</coordinates></Point>\n",
          )
        }
        buf.write_string("      </MultiGeometry>\n")
      }
      LineString(ps) =>
        buf.write_string(
          "      <LineString><coordinates>\{format_kml_coords(ps)}</coordinates></LineString>\n",
        )
      MultiLineString(ls) => {
        buf.write_string("      <MultiGeometry>\n")
        for j = 0; j < ls.length(); j = j + 1 {
          buf.write_string(
            "        <LineString><coordinates>\{format_kml_coords(ls[j])}</coordinates></LineString>\n",
          )
        }
        buf.write_string("      </MultiGeometry>\n")
      }
      Polygon(rs) => write_kml_polygon(buf, rs)
      MultiPolygon(polys) => {
        buf.write_string("      <MultiGeometry>\n")
        for j = 0; j < polys.length(); j = j + 1 {
          write_kml_polygon(buf, polys[j])
        }
        buf.write_string("      </MultiGeometry>\n")
      }
    }
    buf.write_string("    </Placemark>\n")
  }
  buf.write_string("  </Document>\n</kml>\n")
  buf.to_string()
}
