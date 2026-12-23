// Path tracer for the App Store winter scene: triangles, a low sun and a blue
// sky, on the GPU's ray tracing hardware. winter_scene.py writes the input and
// runs this; see it for the file layout.
//
//     pathtrace <folder> <samples>
import Foundation
import Metal
import simd

let shader = """
#include <metal_stdlib>
#include <metal_raytracing>
using namespace metal;
using namespace raytracing;

struct Vertex { packed_float3 position; packed_float3 normal; packed_float3 color; float kind; };
struct Placed { float4x4 transform; uint firstIndex; uint pad0, pad1, pad2; };
struct Scene {
  float4 sun;        // direction to the sun, w = angular radius
  float4 sunColor;
  float4 zenith, horizon;
  float pixelsPerMetre, tilt; uint width, height;
  uint x0, y0, viewWidth, viewHeight;
  uint frame, samples, detailWidth, detailHeight;
  uint4 hidden;      // a box of the view that something will cover
};

static uint hash(uint x) { x ^= x >> 16; x *= 0x7feb352du; x ^= x >> 15; x *= 0x846ca68bu; x ^= x >> 16; return x; }
struct Random {
  uint state;
  float next() { state = state * 747796405u + 2891336453u;
    uint w = ((state >> ((state >> 28) + 4)) ^ state) * 277803737u; w = (w >> 22) ^ w; return float(w) * 2.3283064e-10f; }
  float2 next2() { float a = next(); return float2(a, next()); }
};
static void basis(float3 n, thread float3 &a, thread float3 &b) {
  float s = n.z >= 0 ? 1.0 : -1.0, p = -1.0 / (s + n.z), q = n.x * n.y * p;
  a = float3(1 + s * n.x * n.x * p, s * q, -s * n.x); b = float3(q, s + n.y * n.y * p, -n.y);
}
static float3 sky(float3 d, constant Scene &s) {
  float up = saturate(d.y); return mix(s.horizon.rgb, s.zenith.rgb, pow(up, 0.55));
}

kernel void trace(uint2 at [[thread_position_in_grid]], constant Scene &s [[buffer(0)]],
    device const Vertex *vertices [[buffer(1)]], device const uint *indices [[buffer(2)]],
    device const Placed *placed [[buffer(3)]], device const float *detail [[buffer(4)]],
    device float4 *sum [[buffer(5)]], instance_acceleration_structure world [[buffer(6)]]) {
  if (at.x >= s.viewWidth || at.y >= s.viewHeight) return;
  if (all(at >= s.hidden.xy) && all(at < s.hidden.zw)) return;
  uint slot = at.y * s.viewWidth + at.x;
  Random r{hash(at.x + s.x0 + hash(at.y + hash(s.frame)))};
  float3 look = float3(0, -cos(s.tilt), -sin(s.tilt)), up = float3(0, sin(s.tilt), -cos(s.tilt));
  float3 total = 0;
  intersector<triangle_data, instancing> cast; cast.assume_geometry_type(geometry_type::triangle);
  cast.force_opacity(forced_opacity::opaque);
  for (uint n = 0; n < s.samples; n++) {
    // A soft two-pixel tent, much like a lens.
    float2 u = r.next2() * 2 - 1; u = sign(u) * (1 - sqrt(1 - abs(u)));
    float2 px = (float2(at) + float2(s.x0, s.y0) + 0.5 + u * 0.9) / s.pixelsPerMetre;
    ray path; path.origin = float3(px.x, 0, 0) - up * px.y - look * 40; path.direction = look;
    path.min_distance = 0.001; path.max_distance = 1000;
    float3 carry = 1, light = 0;
    for (uint bounce = 0; bounce < 5; bounce++) {
      cast.accept_any_intersection(false);
      auto hit = cast.intersect(path, world);
      if (hit.type == intersection_type::none) { light += carry * sky(path.direction, s); break; }
      Placed p = placed[hit.instance_id]; uint first = p.firstIndex + hit.primitive_id * 3;
      Vertex a = vertices[indices[first]], b = vertices[indices[first + 1]], c = vertices[indices[first + 2]];
      float2 w = hit.triangle_barycentric_coord; float3 bar = float3(1 - w.x - w.y, w.x, w.y);
      float3 q = path.origin + path.direction * hit.distance;
      float3 normal = float3(a.normal) * bar.x + float3(b.normal) * bar.y + float3(c.normal) * bar.z;
      float3 color = float3(a.color) * bar.x + float3(b.color) * bar.y + float3(c.color) * bar.z;
      float3x3 turn = float3x3(p.transform[0].xyz, p.transform[1].xyz, p.transform[2].xyz);
      float3 e1 = turn * (float3(b.position) - float3(a.position)), e2 = turn * (float3(c.position) - float3(a.position));
      float3 face = normalize(cross(e1, e2));
      normal = normalize(turn * normal);
      if (a.kind > 0.5 && a.kind < 1.5) {
        // Open snow: grooves, groomer marks and grain come from a height image.
        float2 t = float2(q.x, q.z) * s.pixelsPerMetre; int2 size = int2(s.detailWidth, s.detailHeight);
        int2 i = clamp(int2(floor(t - 0.5)), int2(1), size - 3); float2 f = saturate(t - 0.5 - float2(i));
        auto h = [&](int x, int y) { return detail[uint(y) * s.detailWidth + uint(x)]; };
        float dx = mix(h(i.x + 1, i.y) - h(i.x, i.y), h(i.x + 1, i.y + 1) - h(i.x, i.y + 1), f.y);
        float dz = mix(h(i.x, i.y + 1) - h(i.x, i.y), h(i.x + 1, i.y + 1) - h(i.x + 1, i.y), f.x);
        if (all(t > 2) && t.x < s.detailWidth - 3 && t.y < s.detailHeight - 3)
          normal = normalize(normal - float3(dx, 0, dz) * s.pixelsPerMetre);
      }
      if (dot(face, path.direction) > 0) face = -face;
      if (dot(normal, face) < 0) normal = a.kind > 0.5 ? face : -normal;
      float3 t1, t2; float3 from = q + face * 0.002;

      // Straight to the sun.
      basis(s.sun.xyz, t1, t2); float2 v = r.next2(); float rad = sqrt(v.x) * s.sun.w, ang = 6.2831853 * v.y;
      float3 toSun = normalize(s.sun.xyz + (t1 * cos(ang) + t2 * sin(ang)) * rad);
      float facing = dot(normal, toSun);
      // Needles let a little light through.
      if (a.kind > 1.5) facing = max(facing, -0.35 * facing);
      if (facing > 0) {
        ray shade; shade.origin = dot(face, toSun) > 0 ? from : q - face * 0.002; shade.direction = toSun;
        shade.min_distance = 0.001; shade.max_distance = 300;
        cast.accept_any_intersection(true);
        if (cast.intersect(shade, world).type == intersection_type::none)
          light += carry * color * s.sunColor.rgb * facing;
      }
      carry *= color;
      if (bounce > 1) { float keep = max(carry.x, max(carry.y, carry.z)); if (r.next() > keep) break; carry /= keep; }
      basis(normal, t1, t2); v = r.next2(); rad = sqrt(v.x); ang = 6.2831853 * v.y;
      path.direction = normalize(t1 * rad * cos(ang) + t2 * rad * sin(ang) + normal * sqrt(max(0.0, 1 - v.x)));
      path.origin = from;
      if (dot(path.direction, face) < 0) { if (a.kind > 1.5) path.origin = q - face * 0.002; else break; }
    }
    total += min(light, 12.0);
  }
  sum[slot] += float4(total, s.samples);
}
"""

struct Placed { var transform: simd_float4x4; var firstIndex: UInt32; var pad: (UInt32, UInt32, UInt32) = (0, 0, 0) }
struct Scene {
  var sun, sunColor, zenith, horizon: SIMD4<Float>
  var pixelsPerMetre, tilt: Float; var width, height: UInt32
  var x0, y0, viewWidth, viewHeight: UInt32
  var frame, samples, detailWidth, detailHeight: UInt32
  var hidden: SIMD4<UInt32>
}
struct Input: Decodable {
  struct Mesh: Decodable { let firstIndex, count: Int }
  struct Instance: Decodable { let mesh: Int; let transform: [Float] }
  struct View: Decodable { let name: String; let x0, y0, width, height: Int; let hidden: [UInt32] }
  let meshes: [Mesh], instances: [Instance], views: [View]
  let sun, sunColor, zenith, horizon: [Float]
  let pixelsPerMetre, tilt: Float
  let width, height, detailWidth, detailHeight: Int
}

let folder = URL(fileURLWithPath: CommandLine.arguments[1]), samples = Int(CommandLine.arguments[2])!
let input = try JSONDecoder().decode(Input.self, from: Data(contentsOf: folder.appendingPathComponent("scene.json")))
let device = MTLCreateSystemDefaultDevice()!, queue = device.makeCommandQueue()!
func load(_ name: String) throws -> MTLBuffer {
  let data = try Data(contentsOf: folder.appendingPathComponent(name), options: .alwaysMapped)
  return data.withUnsafeBytes { device.makeBuffer(bytes: $0.baseAddress!, length: data.count, options: .storageModeShared)! }
}
let vertices = try load("vertices.bin"), indices = try load("indices.bin"), detail = try load("detail.bin")

func build(_ d: MTLAccelerationStructureDescriptor) -> MTLAccelerationStructure {
  let sizes = device.accelerationStructureSizes(descriptor: d)
  let made = device.makeAccelerationStructure(size: sizes.accelerationStructureSize)!
  let scratch = device.makeBuffer(length: max(sizes.buildScratchBufferSize, 16), options: .storageModePrivate)!
  let commands = queue.makeCommandBuffer()!, encoder = commands.makeAccelerationStructureCommandEncoder()!
  encoder.build(accelerationStructure: made, descriptor: d, scratchBuffer: scratch, scratchBufferOffset: 0)
  encoder.endEncoding(); commands.commit(); commands.waitUntilCompleted()
  if let error = commands.error { fatalError("\(error)") }
  return made
}
let bodies = input.meshes.map { mesh -> MTLAccelerationStructure in
  let g = MTLAccelerationStructureTriangleGeometryDescriptor()
  g.vertexBuffer = vertices; g.vertexStride = 40; g.vertexFormat = .float3
  g.indexBuffer = indices; g.indexBufferOffset = mesh.firstIndex * 4; g.indexType = .uint32
  g.triangleCount = mesh.count / 3; g.opaque = true
  let d = MTLPrimitiveAccelerationStructureDescriptor(); d.geometryDescriptors = [g]
  return build(d)
}
var records: [MTLAccelerationStructureInstanceDescriptor] = [], placed: [Placed] = []
for i in input.instances {
  let t = i.transform  // twelve numbers: three axes, then the position
  var record = MTLAccelerationStructureInstanceDescriptor()
  record.mask = 0xFF; record.accelerationStructureIndex = UInt32(i.mesh); record.options = .opaque
  record.transformationMatrix = MTLPackedFloat4x3(columns: (
    MTLPackedFloat3Make(t[0], t[1], t[2]), MTLPackedFloat3Make(t[3], t[4], t[5]),
    MTLPackedFloat3Make(t[6], t[7], t[8]), MTLPackedFloat3Make(t[9], t[10], t[11])))
  records.append(record)
  placed.append(Placed(transform: simd_float4x4(columns: (
    SIMD4(t[0], t[1], t[2], 0), SIMD4(t[3], t[4], t[5], 0), SIMD4(t[6], t[7], t[8], 0), SIMD4(t[9], t[10], t[11], 1))),
    firstIndex: UInt32(input.meshes[i.mesh].firstIndex)))
}
let whole = MTLInstanceAccelerationStructureDescriptor()
whole.instancedAccelerationStructures = bodies; whole.instanceCount = records.count
whole.instanceDescriptorBuffer = device.makeBuffer(
  bytes: records, length: records.count * MemoryLayout<MTLAccelerationStructureInstanceDescriptor>.stride)!
let world = build(whole)
let placedBuffer = device.makeBuffer(bytes: placed, length: placed.count * MemoryLayout<Placed>.stride)!
let pipeline = try device.makeComputePipelineState(
  function: device.makeLibrary(source: shader, options: nil).makeFunction(name: "trace")!)
func four(_ v: [Float]) -> SIMD4<Float> { SIMD4(v[0], v[1], v[2], v.count > 3 ? v[3] : 0) }

for view in input.views {
  let bytes = view.width * view.height * 16
  let sum = device.makeBuffer(length: bytes, options: .storageModeShared)!
  memset(sum.contents(), 0, bytes)
  let chunk = 4
  for frame in 0..<max(1, samples / chunk) {
    var scene = Scene(
      sun: four(input.sun), sunColor: four(input.sunColor), zenith: four(input.zenith), horizon: four(input.horizon),
      pixelsPerMetre: input.pixelsPerMetre, tilt: input.tilt, width: UInt32(input.width), height: UInt32(input.height),
      x0: UInt32(view.x0), y0: UInt32(view.y0), viewWidth: UInt32(view.width), viewHeight: UInt32(view.height),
      frame: UInt32(frame), samples: UInt32(chunk), detailWidth: UInt32(input.detailWidth), detailHeight: UInt32(input.detailHeight),
      hidden: SIMD4(view.hidden[0], view.hidden[1], view.hidden[2], view.hidden[3]))
    let commands = queue.makeCommandBuffer()!, encoder = commands.makeComputeCommandEncoder()!
    encoder.setComputePipelineState(pipeline)
    encoder.setBytes(&scene, length: MemoryLayout<Scene>.stride, index: 0)
    for (i, b) in [vertices, indices, placedBuffer, detail, sum].enumerated() { encoder.setBuffer(b, offset: 0, index: i + 1) }
    encoder.setAccelerationStructure(world, bufferIndex: 6)
    encoder.useResources(bodies, usage: .read)
    encoder.dispatchThreads(
      MTLSize(width: view.width, height: view.height, depth: 1),
      threadsPerThreadgroup: MTLSize(width: 8, height: 8, depth: 1))
    encoder.endEncoding(); commands.commit(); commands.waitUntilCompleted()
    if let error = commands.error { fatalError("\(error)") }
  }
  try Data(bytesNoCopy: sum.contents(), count: bytes, deallocator: .none)
    .write(to: folder.appendingPathComponent(view.name + ".rgba"))
}
