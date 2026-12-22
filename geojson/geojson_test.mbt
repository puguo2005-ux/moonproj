///|
test "reproject FeatureCollection preserves properties, z-coord, and updates bbox" {
  let fc =
    #|{
    #|  "type": "FeatureCollection",
    #|  "bbox": [116.3974, 39.9093, 117.2009, 39.9093],
    #|  "features": [
    #|    {
    #|      "type": "Feature",
    #|      "id": "bj-1",
    #|      "properties": { "name": "Tiananmen", "rank": 1 },
    #|      "geometry": { "type": "Point", "coordinates": [116.3974, 39.9093, 50.0] }
    #|    },
    #|    {
    #|      "type": "Feature",
    #|      "properties": { "name": "Route" },
    #|      "geometry": {
    #|        "type": "LineString",
    #|        "coordinates": [[116.3974, 39.9093], [117.2009, 39.0842]]
    #|      }
    #|    }
    #|  ]
    #|}
  let projected_str = @geojson.reproject_geojson_str(
    fc, "EPSG:4326", "EPSG:32650",
  )
  let projected = @json.parse(projected_str) catch { _ => panic() }
  let bbox = @geojson.compute_bbox(projected)
  match bbox {
    Some(b) => {
      assert_true((b[0] - 448494.0839).abs() < 0.01)
      assert_true(b[2] > 515000.0)
      assert_true(b[3] > 4417000.0)
    }
    None => panic()
  }

  // Round-trip back to EPSG:4326 and check Z coordinate + Point accuracy
  let back_str = @geojson.reproject_geojson_str(
    projected_str, "EPSG:32650", "EPSG:4326",
  )
  let back = @json.parse(back_str) catch { _ => panic() }
  match back {
    Json::Object(root) =>
      match root.get("features") {
        Some(Json::Array(feats)) =>
          match feats[0] {
            Json::Object(f0) => {
              assert_eq(f0.get("id"), Some(Json::string("bj-1")))
              match f0.get("geometry") {
                Some(Json::Object(g0)) =>
                  match g0.get("coordinates") {
                    Some(Json::Array(coords)) => {
                      assert_eq(coords.length(), 3)
                      match (coords[0], coords[1], coords[2]) {
                        (
                          Json::Number(x, ..),
                          Json::Number(y, ..),
                          Json::Number(z, ..),
                        ) => {
                          assert_true((x - 116.3974).abs() < 1.0e-9)
                          assert_true((y - 39.9093).abs() < 1.0e-9)
                          assert_eq(z, 50.0)
                        }
                        _ => panic()
                      }
                    }
                    _ => panic()
                  }
                _ => panic()
              }
            }
            _ => panic()
          }
        _ => panic()
      }
    _ => panic()
  }
}

///|
test "reproject Polygon with edge densification subdivides long edges" {
  let poly =
    #|{
    #|  "type": "Polygon",
    #|  "coordinates": [[[100.0, 30.0], [110.0, 30.0], [110.0, 40.0], [100.0, 40.0], [100.0, 30.0]]]
    #|}
  let china_aea = "+proj=aea +lat_1=25 +lat_2=47 +lat_0=0 +lon_0=105 +ellps=GRS80 +units=m"
  let dense_str = @geojson.reproject_geojson_str(
    poly,
    "EPSG:4326",
    china_aea,
    max_segment_len=2.0,
  )
  let dense = @json.parse(dense_str) catch { _ => panic() }
  match dense {
    Json::Object(obj) =>
      match obj.get("coordinates") {
        Some(Json::Array(rings)) =>
          match rings[0] {
            // Each 10-degree side split into 5 segments -> 4*5 + 1 = 21 vertices
            Json::Array(pts) => assert_eq(pts.length(), 21)
            _ => panic()
          }
        _ => panic()
      }
    _ => panic()
  }
}

///|
test "reproject GeometryCollection, MultiPolygon, and null Feature geometry" {
  let gc =
    #|{
    #|  "type": "FeatureCollection",
    #|  "features": [
    #|    { "type": "Feature", "properties": {}, "geometry": null },
    #|    {
    #|      "type": "Feature",
    #|      "properties": {},
    #|      "geometry": {
    #|        "type": "GeometryCollection",
    #|        "geometries": [
    #|          { "type": "MultiPoint", "coordinates": [[116.0, 40.0], [121.0, 31.0]] },
    #|          {
    #|            "type": "MultiPolygon",
    #|            "coordinates": [[[[116.0, 39.0], [117.0, 39.0], [117.0, 40.0], [116.0, 39.0]]]]
    #|          }
    #|        ]
    #|      }
    #|    }
    #|  ]
    #|}
  let out = @geojson.reproject_geojson_str(gc, "EPSG:4326", "EPSG:3857")
  let back = @geojson.reproject_geojson_str(out, "EPSG:3857", "EPSG:4326")
  let parsed = @json.parse(back) catch { _ => panic() }
  let bbox = @geojson.compute_bbox(parsed)
  match bbox {
    Some(b) => {
      assert_true((b[0] - 116.0).abs() < 1.0e-9)
      assert_true((b[1] - 31.0).abs() < 1.0e-9)
      assert_true((b[2] - 121.0).abs() < 1.0e-9)
      assert_true((b[3] - 40.0).abs() < 1.0e-9)
    }
    None => panic()
  }
}
