import { useEffect, useMemo, useRef } from 'react';
import * as THREE from 'three';
import { useFrame, useThree } from '@react-three/fiber';

interface SelectiveBlurRendererProps {
  /** Target blur intensity: 0 = crisp bird's-eye, ~0.28 = subtle hover focus, 1 = deep 3D focus */
  targetBlur: number;
  /** Target calm background dim/desaturation amount (0..1) */
  targetDim: number;
  /** Whether Layer 1 contains a hero province to composite sharply over the blurred background */
  hasHero: boolean;
  /** Reduces blur render-target resolution & disables MSAA/extra pass on mobile GPUs */
  isMobile?: boolean;
}

const VERTEX_SHADER = /* glsl */ `
  varying vec2 vUv;
  void main() {
    vUv = uv;
    gl_Position = vec4(position.xy, 0.0, 1.0);
  }
`;

// 9-tap separable Gaussian blur with optional warm paper desaturation/dimming on final pass
const BLUR_FRAGMENT_SHADER = /* glsl */ `
  uniform sampler2D tDiffuse;
  uniform vec2 uResolution;
  uniform vec2 uDirection;
  uniform float uRadius;
  uniform float uDim;
  varying vec2 vUv;

  void main() {
    vec2 texel = uDirection / uResolution * uRadius;

    vec4 sum = texture2D(tDiffuse, vUv) * 0.2270270270;
    sum += texture2D(tDiffuse, vUv + texel * 1.3846153846) * 0.3162162162;
    sum += texture2D(tDiffuse, vUv - texel * 1.3846153846) * 0.3162162162;
    sum += texture2D(tDiffuse, vUv + texel * 3.2307692308) * 0.0702702703;
    sum += texture2D(tDiffuse, vUv - texel * 3.2307692308) * 0.0702702703;

    if (uDim > 0.001) {
      float lum = dot(sum.rgb, vec3(0.299, 0.587, 0.114));
      vec3 muted = mix(sum.rgb, vec3(lum), uDim * 0.32);
      // Softly blend toward calm cartographic sea-blue (#B2D0E4) so background stays serene
      vec3 seaMist = vec3(0.698, 0.816, 0.894);
      sum.rgb = mix(muted, seaMist, uDim * 0.36);
    }

    gl_FragColor = sum;
  }
`;

/**
 * Custom Two-Pass GPU Selective Blur Renderer:
 * - Layer 0 (all non-focused provinces + map table) is rendered into an offscreen
 *   WebGLRenderTarget, blurred smoothly in 2 separable Gaussian passes, and blitted to screen.
 * - Layer 1 (the hovered or zoomed 3D hero province + 3D depot pins) is then rendered
 *   directly on top with a cleared depth buffer -> 100% razor-sharp with zero edge bleeding!
 */
export function SelectiveBlurRenderer({
  targetBlur,
  targetDim,
  hasHero,
  isMobile = false,
}: SelectiveBlurRendererProps) {
  const { gl, scene, camera, size } = useThree();

  const currentBlur = useRef(0);
  const currentDim = useRef(0);

  const post = useMemo(() => {
    const orthoCam = new THREE.OrthographicCamera(-1, 1, 1, -1, 0, 1);
    const quadGeo = new THREE.PlaneGeometry(2, 2);

    const hMat = new THREE.ShaderMaterial({
      vertexShader: VERTEX_SHADER,
      fragmentShader: BLUR_FRAGMENT_SHADER,
      uniforms: {
        tDiffuse: { value: null },
        uResolution: { value: new THREE.Vector2(1, 1) },
        uDirection: { value: new THREE.Vector2(1, 0) },
        uRadius: { value: 0 },
        uDim: { value: 0 },
      },
      depthTest: false,
      depthWrite: false,
    });

    const vMat = new THREE.ShaderMaterial({
      vertexShader: VERTEX_SHADER,
      fragmentShader: BLUR_FRAGMENT_SHADER,
      uniforms: {
        tDiffuse: { value: null },
        uResolution: { value: new THREE.Vector2(1, 1) },
        uDirection: { value: new THREE.Vector2(0, 1) },
        uRadius: { value: 0 },
        uDim: { value: 0 },
      },
      depthTest: false,
      depthWrite: false,
    });

    const hScene = new THREE.Scene();
    hScene.add(new THREE.Mesh(quadGeo, hMat));

    const vScene = new THREE.Scene();
    vScene.add(new THREE.Mesh(quadGeo, vMat));

    const rtOpts: THREE.RenderTargetOptions = {
      minFilter: THREE.LinearFilter,
      magFilter: THREE.LinearFilter,
      format: THREE.RGBAFormat,
      type: THREE.UnsignedByteType,
      depthBuffer: true,
      samples: isMobile ? 0 : 2,
    };

    const rtA = new THREE.WebGLRenderTarget(1, 1, rtOpts);
    const rtB = new THREE.WebGLRenderTarget(1, 1, { ...rtOpts, depthBuffer: false, samples: 0 });

    return { orthoCam, quadGeo, hMat, vMat, hScene, vScene, rtA, rtB };
  }, [isMobile]);

  // Keep render targets synced with canvas pixel size (half-scale on mobile -> ~78% fewer blur pixels)
  useEffect(() => {
    const dpr = gl.getPixelRatio();
    const scale = isMobile ? 0.45 : 1.0;
    const w = Math.max(1, Math.floor(size.width * dpr * scale));
    const h = Math.max(1, Math.floor(size.height * dpr * scale));
    post.rtA.setSize(w, h);
    post.rtB.setSize(w, h);
    post.hMat.uniforms.uResolution.value.set(w, h);
    post.vMat.uniforms.uResolution.value.set(w, h);
  }, [gl, size.width, size.height, post, isMobile]);

  useEffect(() => {
    return () => {
      post.rtA.dispose();
      post.rtB.dispose();
      post.quadGeo.dispose();
      post.hMat.dispose();
      post.vMat.dispose();
    };
  }, [post]);

  // Priority 1 takes over rendering cleanly after all scene animations (priority 0) complete
  useFrame((_, rawDelta) => {
    const dt = Math.min(rawDelta, 0.05);
    const speed = targetBlur > currentBlur.current ? 6.5 : 8.5;
    currentBlur.current = THREE.MathUtils.lerp(
      currentBlur.current,
      targetBlur,
      1 - Math.exp(-speed * dt),
    );
    currentDim.current = THREE.MathUtils.lerp(
      currentDim.current,
      targetDim,
      1 - Math.exp(-speed * dt),
    );

    const blur = currentBlur.current;
    const dim = currentDim.current;

    if (!hasHero || blur < 0.015) {
      camera.layers.enableAll();
      gl.setRenderTarget(null);
      gl.autoClear = true;
      gl.render(scene, camera);
      return;
    }

    const dpr = gl.getPixelRatio();
    // Multi-radius smooth blur scaled by DPR (and downsampled RT factor on mobile)
    const blurRadius = blur * (isMobile ? 2.4 : 4.2) * dpr;

    // 1. Render background (Layer 0) into rtA
    camera.layers.set(0);
    gl.setRenderTarget(post.rtA);
    gl.autoClear = true;
    gl.render(scene, camera);

    // 2. Horizontal blur rtA -> rtB
    post.hMat.uniforms.tDiffuse.value = post.rtA.texture;
    post.hMat.uniforms.uDirection.value.set(1, 0);
    post.hMat.uniforms.uRadius.value = blurRadius;
    post.hMat.uniforms.uDim.value = 0;
    gl.setRenderTarget(post.rtB);
    gl.render(post.hScene, post.orthoCam);

    // 3. Second subtle pass (rtB -> rtA) on desktop when deeply zoomed for creamy lens bokeh
    if (!isMobile && blur > 0.35) {
      post.hMat.uniforms.tDiffuse.value = post.rtB.texture;
      post.hMat.uniforms.uDirection.value.set(0, 1);
      post.hMat.uniforms.uRadius.value = blurRadius * 0.9;
      gl.setRenderTarget(post.rtA);
      gl.render(post.hScene, post.orthoCam);

      post.hMat.uniforms.tDiffuse.value = post.rtA.texture;
      post.hMat.uniforms.uDirection.value.set(1, 0);
      post.hMat.uniforms.uRadius.value = blurRadius * 1.15;
      gl.setRenderTarget(post.rtB);
      gl.render(post.hScene, post.orthoCam);
    }

    // 4. Vertical blur rtB -> Screen with calm mineral-paper dimming
    post.vMat.uniforms.tDiffuse.value = post.rtB.texture;
    post.vMat.uniforms.uRadius.value = blurRadius * (!isMobile && blur > 0.35 ? 1.15 : 1.0);
    post.vMat.uniforms.uDim.value = dim;
    gl.setRenderTarget(null);
    gl.autoClear = true;
    gl.render(post.vScene, post.orthoCam);

    // 5. Render razor-sharp 3D Hero Province (Layer 1) cleanly on top
    const prevBg = scene.background;
    scene.background = null;
    gl.autoClear = false;
    gl.clearDepth();
    camera.layers.set(1);
    gl.render(scene, camera);
    scene.background = prevBg;
    gl.autoClear = true;

    // 6. Restore all layers so R3F raycaster hits every active province cleanly
    camera.layers.enableAll();
  }, 1);

  return null;
}
