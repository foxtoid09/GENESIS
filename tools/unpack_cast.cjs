/* Unpack the CC0 pedestrian meshes from Revline and reduce the full-resolution LOD.
   Run via generate_cast.py, with meshoptimizer 0.25.0 in the build cache. */
const fs = require("node:fs");
const path = require("node:path");
const { MeshoptDecoder: decoder, MeshoptSimplifier: simplify } =
    require(path.resolve("node_modules/meshoptimizer"));

async function main() {
    await Promise.all([decoder.ready, simplify.ready]);
    for (const id of process.argv.slice(2)) {
        const src = fs.readFileSync(id + ".glb");
        const size = src.readUInt32LE(12);
        const doc = JSON.parse(src.subarray(20, 20 + size));
        const bytes = src.subarray(28 + size);
        const primitive = doc.meshes[0].primitives[0];
        function read(index) {
            const a = doc.accessors[index];
            const ext = doc.bufferViews[a.bufferView].extensions.EXT_meshopt_compression;
            const output = new Uint8Array(ext.count * ext.byteStride);
            decoder.decodeGltfBuffer(output, ext.count, ext.byteStride,
                bytes.subarray(ext.byteOffset, ext.byteOffset + ext.byteLength), ext.mode, ext.filter);
            const Type = {5120:Int8Array, 5121:Uint8Array, 5123:Uint16Array, 5126:Float32Array}[a.componentType];
            const n = {SCALAR:1,VEC2:2,VEC3:3,VEC4:4}[a.type];
            const stride = ext.byteStride / Type.BYTES_PER_ELEMENT;
            const data = new Type(output.buffer, a.byteOffset || 0);
            const result = new Float32Array(n * a.count);
            for (let i = 0; i < a.count; i++) {
                for (let j = 0; j < n; j++) {
                    result[i*n+j] = data[i*stride+j] / (a.normalized ? (Type === Int8Array ? 127 : 255) : 1);
                }
            }
            return result;
        }
        const attrs = {};
        for (const [key, index] of Object.entries(primitive.attributes)) attrs[key] = read(index);
        const pos = attrs.POSITION;
        // Split by the source roughness tags, so hair cards and shoe seams
        // cannot consume the budget needed by the eyelids and lips.
        const tags = attrs.COLOR_0;
        const original = read(primitive.indices);
        const groups = new Map();
        const browVertices = [];
        for (let i=0; i<pos.length/3; i++) {
            if (Math.round(tags[4*i]*255)===204) browVertices.push(i);
        }
        // Each pinned source places the two 63-vertex brows before its lashes.
        const brows = new Set(browVertices.slice(0,126));
        for (let i=0; i<original.length; i+=3) {
            const a=original[i];
            const tag=Math.round(tags[4*a]*255);
            if (tag===204 && !brows.has(a)) continue;
            if (!groups.has(tag)) groups.set(tag,[]);
            groups.get(tag).push(original[i],original[i+1],original[i+2]);
        }
        const faces=[];
        const priority = new Float32Array(pos.length/3*5);
        const eyeY=doc.nodes[22].extras.head[1];
        for (let i=0; i<pos.length/3; i++) {
            const face = pos[i*3+1]>eyeY-.09 && pos[i*3+2]>.05;
            for (let j=0;j<3;j++) priority[i*5+j]=attrs.NORMAL[3*i+j]*(face ? 8 : 1);
            priority[i*5+3]=attrs.TEXCOORD_0[2*i];
            priority[i*5+4]=attrs.TEXCOORD_0[2*i+1];
        }
        // Eye, brow, skin, hair, shoes, clothing.
        const budgets={20:172,204:84,140:1660,153:490,115:270,209:1060};
        for (const [tag,group] of groups) {
            const [tris]=simplify.simplifyWithAttributes(
                new Uint32Array(group),pos,3,priority,5,[.003,.003,.003,.02,.02],
                null,budgets[tag]*3,1,["Sparse","Prune"]);
            faces.push(...tris);

        }
        for (const key in attrs) attrs[key] = Array.from(attrs[key]);
        console.log(id, faces.length/3);
        fs.writeFileSync(id+".json",JSON.stringify({attrs,faces:Array.from(faces),nodes:doc.nodes.slice(0,53)}));
    }
}
main().catch(err => { console.error(err); process.exitCode = 1; });
