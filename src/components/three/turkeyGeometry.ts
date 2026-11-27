import * as THREE from 'three';
import { SVGLoader } from 'three/examples/jsm/loaders/SVGLoader.js';
import type { ProvinceDisasterData } from '../../types/disaster';

export const SVG_CENTER_X = 525.5;
export const SVG_CENTER_Y = 366;
export const MAP_SCALE = 0.025;
export const BASE_DEPTH = 0.34;

export interface Province3DMeshData {
  id: string;
  geometry: THREE.ExtrudeGeometry;
  borderGeometry: THREE.BufferGeometry;
  centerX: number;
  centerZ: number;
  width: number;
  depth: number;
}

/** Convert SVG (x, y) into 3D world tabletop (x, z) coordinates */
export function svgToWorldXZ(sx: number, sy: number): [number, number] {
  return [(sx - SVG_CENTER_X) * MAP_SCALE, (sy - SVG_CENTER_Y) * MAP_SCALE];
}

const geometryCache = new Map<string, Province3DMeshData>();

/**
 * Parses a province SVG path via Three.js SVGLoader and builds a true 3D
 * bevelled ExtrudeGeometry resting on the XZ plane (extruded upwards along +Y).
 */
export function getProvince3DMeshData(city: ProvinceDisasterData): Province3DMeshData {
  const cached = geometryCache.get(city.id);
  if (cached) return cached;

  const loader = new SVGLoader();
  const markup = `<svg xmlns="http://www.w3.org/2000/svg"><path d="${city.path}" /></svg>`;
  const parsed = loader.parse(markup);

  const shapes: THREE.Shape[] = [];
  for (const path of parsed.paths) {
    const pathShapes = SVGLoader.createShapes(path);
    for (const s of pathShapes) {
      shapes.push(s);
    }
  }

  // Transform shapes from SVG coordinates into centered metric units (Y flipped so North = +Y in shape)
  const transformedShapes = shapes.map((shape) => {
    const pts = shape.getPoints(12);
    const mapped = pts.map(
      (p) => new THREE.Vector2((p.x - SVG_CENTER_X) * MAP_SCALE, -(p.y - SVG_CENTER_Y) * MAP_SCALE),
    );
    const nextShape = new THREE.Shape(mapped);

    if (shape.holes && shape.holes.length > 0) {
      shape.holes.forEach((hole) => {
        const hPts = hole.getPoints(8).map(
          (p) =>
            new THREE.Vector2((p.x - SVG_CENTER_X) * MAP_SCALE, -(p.y - SVG_CENTER_Y) * MAP_SCALE),
        );
        nextShape.holes.push(new THREE.Path(hPts));
      });
    }
    return nextShape;
  });

  const geometry = new THREE.ExtrudeGeometry(transformedShapes, {
    depth: BASE_DEPTH,
    bevelEnabled: true,
    bevelThickness: 0.042,
    bevelSize: 0.022,
    bevelOffset: 0,
    bevelSegments: 3,
    curveSegments: 8,
  });

  // Rotate from XY+Z into tabletop XZ+Y (so +Y is upward extrusion, -Z is North, +Z is South)
  geometry.rotateX(-Math.PI / 2);
  geometry.computeVertexNormals();
  geometry.computeBoundingBox();

  const bbox = geometry.boundingBox!;
  const centerX = (bbox.min.x + bbox.max.x) / 2;
  const centerZ = (bbox.min.z + bbox.max.z) / 2;
  const width = Math.max(0.45, bbox.max.x - bbox.min.x);
  const depth = Math.max(0.45, bbox.max.z - bbox.min.z);

  // Build crisp top contour border line segments along the province perimeter
  const borderPositions: number[] = [];
  const topY = BASE_DEPTH + 0.048;
  for (const shape of transformedShapes) {
    const pts = shape.getPoints(10);
    for (let i = 0; i < pts.length; i++) {
      const a = pts[i];
      const b = pts[(i + 1) % pts.length];
      // Remember rotateX(-PI/2) maps (x, y, 0) -> (x, 0, -y)
      borderPositions.push(a.x, topY, -a.y, b.x, topY, -b.y);
    }
  }
  const borderGeometry = new THREE.BufferGeometry();
  borderGeometry.setAttribute(
    'position',
    new THREE.Float32BufferAttribute(borderPositions, 3),
  );

  const data: Province3DMeshData = {
    id: city.id,
    geometry,
    borderGeometry,
    centerX,
    centerZ,
    width,
    depth,
  };

  geometryCache.set(city.id, data);
  return data;
}
