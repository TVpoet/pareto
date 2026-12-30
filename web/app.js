// MoonBit Pareto Studio v0.2.0 — Zero-CDN Interactive Browser Application
// Directly calls pure MoonBit ES-module exports from ./pareto_engine.js

const SOLVER_META = {
  smsemoa: {
    id: "smsemoa",
    label: "SMS-EMOA",
    longLabel: "SMS-EMOA (Exact HV)",
    color: "#ea580c",
    fill: "rgba(234, 88, 12, 0.14)",
  },
  nsga2: {
    id: "nsga2",
    label: "NSGA-II",
    longLabel: "NSGA-II (Crowding)",
    color: "#2563eb",
    fill: "rgba(37, 99, 235, 0.12)",
  },
  moead_tch: {
    id: "moead_tch",
    label: "MOEA/D (Tch)",
    longLabel: "MOEA/D (Tchebycheff)",
    color: "#0d9488",
    fill: "rgba(13, 148, 136, 0.12)",
  },
  moead_pbi: {
    id: "moead_pbi",
    label: "MOEA/D (PBI)",
    longLabel: "MOEA/D (PBI θ=5)",
    color: "#7c3aed",
    fill: "rgba(124, 58, 237, 0.12)",
  },
};

const PROBLEM_INFO = {
  tpms_3d: {
    title: "3D TPMS Lattice Metamaterial",
    desc: "Continuous 4-variable Gibson-Ashby TPMS metamaterial design: maximize E*/Es, minimize relative density ρ, minimize peak stress factor Kt.",
  },
  zdt1: {
    title: "ZDT1 (2D Convex Front)",
    desc: "Classic 10-variable bi-objective convex benchmark with analytical Pareto front f2 = 1 − √f1 and continuum HV = 2/3 wrt [1, 1].",
  },
  zdt2: {
    title: "ZDT2 (2D Non-Convex Front)",
    desc: "10-variable bi-objective non-convex benchmark with analytical Pareto front f2 = 1 − f1² (tests non-convex decomposition & HV selection).",
  },
  zdt3: {
    title: "ZDT3 (2D Disconnected 5-Region)",
    desc: "10-variable disconnected 5-region Pareto front f2 = 1 − √f1 − f1·sin(10πf1) spanning negative f2 regions.",
  },
  dtlz2_3d: {
    title: "3D DTLZ2 (Unit Octant Sphere)",
    desc: "7-variable 3-objective spherical benchmark with exact Pareto surface f1² + f2² + f3² = 1 in the positive octant.",
  },
};

const CUSTOM_PRESETS = {
  tpms3d: {
    csv: `# 3D TPMS Lattice Metamaterial Candidates (Mixed Max/Min/Min)
Stiffness_E, Density_rho, Stress_Kt
0.258, 0.445, 2.18
0.231, 0.398, 2.24
0.198, 0.342, 2.38
0.165, 0.289, 2.58
0.132, 0.240, 2.84
0.098, 0.192, 3.22
0.068, 0.148, 3.79
0.142, 0.315, 2.95
0.175, 0.356, 2.71
0.112, 0.268, 3.35
0.214, 0.371, 2.31
0.084, 0.170, 3.48`,
    dirs: "max, min, min",
    ref: "0.005, 0.52, 6.0",
  },
  coldplate4d: {
    csv: `# 4D EV Battery Cold-Plate Microchannel Designs (Exact 4D WFG HV)
dT_max_K, Spread_K, Pump_W, Mass_kg
9.45, 2.12, 19.8, 2.34
10.18, 1.94, 14.2, 2.21
11.20, 1.78, 9.65, 2.08
12.65, 1.65, 6.10, 1.96
8.92, 2.48, 26.4, 2.49
10.85, 2.05, 11.4, 2.15
13.40, 1.92, 4.35, 1.85
11.95, 2.35, 16.5, 2.42
10.60, 2.24, 18.2, 2.38
9.88, 2.01, 16.1, 2.28
12.10, 1.72, 7.80, 2.02`,
    dirs: "min, min, min, min",
    ref: "18.0, 4.0, 35.0, 3.0",
  },
  bi2d: {
    csv: `# Bi-Objective Structural Mass vs Compliance Trade-Off
Mass_kg, Compliance_J
1.12, 8.90
1.38, 6.10
1.74, 4.05
2.18, 2.75
2.75, 1.92
3.45, 1.44
4.30, 1.18
2.40, 4.20
3.10, 3.05
1.95, 5.10`,
    dirs: "min, min",
    ref: "5.0, 10.0",
  },
};

// Application state
const state = {
  engine: null,
  activeTab: "arena",
  arenaRuns: [], // array of { solver, data, elapsedMs }
  arenaActiveSolver: "smsemoa",
  arenaHighlightIdx: -1,
  arenaCamera: { yaw: 0.68, pitch: 0.44, zoom: 1.0 },
  arenaHoverItems: [],
  hvHoverMeta: null,
  hvHoverX: null,
  customResult: null,
  customElapsedMs: 0,
  customHighlightIdx: -1,
  customCamera: { yaw: 0.68, pitch: 0.44, zoom: 1.0 },
  customHoverItems: [],
  customInitialized: false,
};

// DOM references
const el = {
  engineStatus: document.getElementById("engine-status"),
  engineStatusText: document.getElementById("engine-status-text"),
  globalBanner: document.getElementById("global-banner"),
  tabBtns: document.querySelectorAll(".tab-btn"),
  panelArena: document.getElementById("panel-arena"),
  panelCustom: document.getElementById("panel-custom"),

  // Arena controls
  problem: document.getElementById("arena-problem"),
  solver: document.getElementById("arena-solver"),
  pop: document.getElementById("arena-pop"),
  gens: document.getElementById("arena-gens"),
  seed: document.getElementById("arena-seed"),
  runBtn: document.getElementById("arena-run-btn"),
  problemDesc: document.getElementById("arena-problem-desc"),
  runtimeBadge: document.getElementById("arena-runtime-badge"),

  // KPI / Comparison
  kpiSingle: document.getElementById("arena-kpi-single"),
  kpiHv: document.getElementById("kpi-hv"),
  kpiHvSub: document.getElementById("kpi-hv-sub"),
  kpiIgdp: document.getElementById("kpi-igdp"),
  kpiGdp: document.getElementById("kpi-gdp"),
  kpiR2: document.getElementById("kpi-r2"),
  kpiSpacing: document.getElementById("kpi-spacing"),
  kpiFrontSize: document.getElementById("kpi-front-size"),
  kpiEvals: document.getElementById("kpi-evals"),
  kpiRuntime: document.getElementById("kpi-runtime"),
  compareCard: document.getElementById("arena-compare-card"),
  compareTotalTime: document.getElementById("compare-total-time"),
  compareTbody: document.getElementById("compare-tbody"),

  // Canvases
  frontPlotTitle: document.getElementById("front-plot-title"),
  frontPlotSub: document.getElementById("front-plot-sub"),
  view3dControls: document.getElementById("view3d-controls"),
  frontLegend: document.getElementById("front-legend"),
  frontStage: document.getElementById("arena-front-stage"),
  frontCanvas: document.getElementById("arena-front-canvas"),
  frontTooltip: document.getElementById("arena-front-tooltip"),

  hvPlotSub: document.getElementById("hv-plot-sub"),
  hvPlotRefBadge: document.getElementById("hv-plot-ref-badge"),
  hvLegend: document.getElementById("hv-legend"),
  hvStage: document.getElementById("arena-hv-stage"),
  hvCanvas: document.getElementById("arena-hv-canvas"),
  hvTooltip: document.getElementById("arena-hv-tooltip"),

  // Arena candidate table
  candidateSolverPills: document.getElementById("candidate-solver-pills"),
  tableSort: document.getElementById("arena-table-sort"),
  candidateCountBadge: document.getElementById("candidate-count-badge"),
  candidateThead: document.getElementById("arena-candidate-thead"),
  candidateTbody: document.getElementById("arena-candidate-tbody"),

  // Custom evaluator
  customCsv: document.getElementById("custom-csv"),
  customDirs: document.getElementById("custom-dirs"),
  customRef: document.getElementById("custom-ref"),
  customEvalBtn: document.getElementById("custom-eval-btn"),
  customRuntimeBadge: document.getElementById("custom-runtime-badge"),
  customErrorBanner: document.getElementById("custom-error-banner"),
  customPlotTitle: document.getElementById("custom-plot-title"),
  customPlotSub: document.getElementById("custom-plot-sub"),
  customView3dControls: document.getElementById("custom-view3d-controls"),
  customLegend: document.getElementById("custom-legend"),
  customStage: document.getElementById("custom-front-stage"),
  customCanvas: document.getElementById("custom-front-canvas"),
  customTooltip: document.getElementById("custom-front-tooltip"),
  ckpiAlgo: document.getElementById("ckpi-algo"),
  ckpiDim: document.getElementById("ckpi-dim"),
  ckpiHv: document.getElementById("ckpi-hv"),
  ckpiRef: document.getElementById("ckpi-ref"),
  ckpiCount: document.getElementById("ckpi-count"),
  ckpiSpacing: document.getElementById("ckpi-spacing"),
  ckpiSpread: document.getElementById("ckpi-spread"),
  ckpiKnee: document.getElementById("ckpi-knee"),
  ckpiTopsis: document.getElementById("ckpi-topsis"),
  ckpiRuntime: document.getElementById("ckpi-runtime"),
  customTableSort: document.getElementById("custom-table-sort"),
  customResultThead: document.getElementById("custom-result-thead"),
  customResultTbody: document.getElementById("custom-result-tbody"),
};

// ==================== NUMBER & FORMAT HELPERS ====================

function fmtNum(v, digits = 4) {
  if (v === null || v === undefined || !Number.isFinite(v)) return "—";
  const abs = Math.abs(v);
  if (abs === 0) return "0.0000".slice(0, digits + 2);
  if (abs >= 1000 || abs < 1e-3) return v.toExponential(2);
  if (abs >= 100) return v.toFixed(Math.min(2, digits));
  if (abs >= 10) return v.toFixed(Math.min(3, digits));
  return v.toFixed(digits);
}

function fmtAxisTick(v) {
  if (!Number.isFinite(v)) return "";
  if (Math.abs(v) < 1e-12) return "0";
  const abs = Math.abs(v);
  if (abs >= 100) return v.toFixed(0);
  if (abs >= 10) return v.toFixed(1);
  if (abs >= 1) return v.toFixed(2);
  return v.toFixed(3);
}

function dirArrow(dir) {
  return dir === "max" ? "↑ Max" : "↓ Min";
}

function escapeHtml(str) {
  return String(str)
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;");
}

function setupHiDPICanvas(canvas) {
  const rect = canvas.parentElement.getBoundingClientRect();
  const dpr = Math.min(window.devicePixelRatio || 1, 2.5);
  const w = Math.max(260, Math.floor(rect.width));
  const h = Math.max(240, Math.floor(rect.height));
  if (canvas.width !== Math.floor(w * dpr) || canvas.height !== Math.floor(h * dpr)) {
    canvas.width = Math.floor(w * dpr);
    canvas.height = Math.floor(h * dpr);
  }
  const ctx = canvas.getContext("2d");
  ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
  return { ctx, w, h };
}

function niceBounds(minVal, maxVal, padFrac = 0.08) {
  let lo = minVal;
  let hi = maxVal;
  if (!Number.isFinite(lo) || !Number.isFinite(hi)) return [0, 1];
  if (Math.abs(hi - lo) < 1e-12) {
    const delta = Math.abs(lo) > 1e-6 ? Math.abs(lo) * 0.2 : 0.5;
    return [lo - delta, hi + delta];
  }
  const span = hi - lo;
  lo -= span * padFrac;
  hi += span * padFrac;
  return [lo, hi];
}

// ==================== SHAPE DRAWING PRIMITIVES ====================

function drawStar(ctx, cx, cy, outerR, innerR, points = 5) {
  ctx.beginPath();
  for (let i = 0; i < points * 2; i++) {
    const r = i % 2 === 0 ? outerR : innerR;
    const angle = (i * Math.PI) / points - Math.PI / 2;
    const x = cx + Math.cos(angle) * r;
    const y = cy + Math.sin(angle) * r;
    if (i === 0) ctx.moveTo(x, y);
    else ctx.lineTo(x, y);
  }
  ctx.closePath();
}

function drawDiamond(ctx, cx, cy, r) {
  ctx.beginPath();
  ctx.moveTo(cx, cy - r);
  ctx.lineTo(cx + r, cy);
  ctx.lineTo(cx, cy + r);
  ctx.lineTo(cx - r, cy);
  ctx.closePath();
}

function drawCross(ctx, cx, cy, r) {
  ctx.beginPath();
  ctx.moveTo(cx - r, cy - r);
  ctx.lineTo(cx + r, cy + r);
  ctx.moveTo(cx + r, cy - r);
  ctx.lineTo(cx - r, cy + r);
}

function drawTagPill(ctx, text, x, y, bg, border, fg, canvasW, canvasH) {
  ctx.save();
  ctx.font = "600 10.5px ui-sans-serif, -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif";
  const padX = 6;
  const textW = ctx.measureText(text).width;
  const pillW = textW + padX * 2;
  const pillH = 18;
  let px = x;
  let py = y;
  if (px + pillW > canvasW - 8) px = canvasW - pillW - 8;
  if (px < 8) px = 8;
  if (py < 8) py = 8;
  if (py + pillH > canvasH - 8) py = canvasH - pillH - 8;

  ctx.beginPath();
  ctx.roundRect(px, py, pillW, pillH, 9);
  ctx.fillStyle = bg;
  ctx.fill();
  ctx.lineWidth = 1;
  ctx.strokeStyle = border;
  ctx.stroke();

  ctx.fillStyle = fg;
  ctx.textAlign = "left";
  ctx.textBaseline = "middle";
  ctx.fillText(text, px + padX, py + pillH / 2 + 0.5);
  ctx.restore();
}

// ==================== 2D PARETO SCATTER RENDERER ====================

function render2DScatter(canvas, config) {
  const { ctx, w, h } = setupHiDPICanvas(canvas);
  ctx.clearRect(0, 0, w, h);
  ctx.fillStyle = "#ffffff";
  ctx.fillRect(0, 0, w, h);

  const {
    series, // [{ label, color, points, kneeIdx, topsisIdx, hvContribs, topsisScores, isActive }]
    referenceFront,
    dominatedPoints,
    refPoint,
    axisLabels,
    directions,
    highlightIdx,
  } = config;

  const pad = { left: 60, right: 24, top: 20, bottom: 48 };
  const pw = w - pad.left - pad.right;
  const ph = h - pad.top - pad.bottom;

  // Gather data bounds
  let minX = Infinity, maxX = -Infinity, minY = Infinity, maxY = -Infinity;
  const includePt = (p) => {
    if (!p || p.length < 2) return;
    if (p[0] < minX) minX = p[0];
    if (p[0] > maxX) maxX = p[0];
    if (p[1] < minY) minY = p[1];
    if (p[1] > maxY) maxY = p[1];
  };
  for (const s of series) s.points.forEach(includePt);
  if (referenceFront) referenceFront.forEach(includePt);
  if (dominatedPoints) dominatedPoints.forEach(includePt);
  if (refPoint) includePt(refPoint);

  const [x0, x1] = niceBounds(minX, maxX, 0.08);
  const [y0, y1] = niceBounds(minY, maxY, 0.08);
  const mapX = (vx) => pad.left + ((vx - x0) / (x1 - x0)) * pw;
  const mapY = (vy) => pad.top + ph - ((vy - y0) / (y1 - y0)) * ph;

  // Subtle reference point guide lines
  if (refPoint && refPoint.length >= 2) {
    const rx = mapX(refPoint[0]);
    const ry = mapY(refPoint[1]);
    ctx.save();
    ctx.setLineDash([4, 4]);
    ctx.strokeStyle = "rgba(225, 29, 72, 0.35)";
    ctx.lineWidth = 1.1;
    ctx.beginPath();
    ctx.moveTo(rx, pad.top);
    ctx.lineTo(rx, pad.top + ph);
    ctx.moveTo(pad.left, ry);
    ctx.lineTo(pad.left + pw, ry);
    ctx.stroke();
    ctx.setLineDash([]);

    ctx.fillStyle = "#e11d48";
    ctx.fillRect(rx - 3.5, ry - 3.5, 7, 7);
    ctx.font = "600 10.5px ui-monospace, monospace";
    ctx.textAlign = rx > pad.left + pw - 42 ? "right" : "left";
    ctx.textBaseline = ry < pad.top + 18 ? "top" : "bottom";
    ctx.fillText("Ref", rx + (rx > pad.left + pw - 42 ? -7 : 7), ry + (ry < pad.top + 18 ? 6 : -5));
    ctx.restore();
  }

  // Analytical reference front curve (handle disconnected ZDT3 breaks smoothly)
  if (referenceFront && referenceFront.length >= 2) {
    const sortedRef = [...referenceFront].sort((a, b) => a[0] - b[0]);
    const jumpThresh = (x1 - x0) * 0.08;
    const jumpYThresh = (y1 - y0) * 0.14;
    ctx.save();
    ctx.strokeStyle = "#64748b";
    ctx.lineWidth = 1.6;
    ctx.setLineDash([5, 4]);
    ctx.beginPath();
    for (let i = 0; i < sortedRef.length; i++) {
      const px = mapX(sortedRef[i][0]);
      const py = mapY(sortedRef[i][1]);
      if (i === 0) {
        ctx.moveTo(px, py);
      } else {
        const dx = Math.abs(sortedRef[i][0] - sortedRef[i - 1][0]);
        const dy = Math.abs(sortedRef[i][1] - sortedRef[i - 1][1]);
        if (dx > jumpThresh || dy > jumpYThresh) {
          ctx.moveTo(px, py);
        } else {
          ctx.lineTo(px, py);
        }
      }
    }
    ctx.stroke();
    ctx.restore();
  }

  // Dominated points (Tab 2)
  if (dominatedPoints && dominatedPoints.length > 0) {
    ctx.save();
    ctx.strokeStyle = "#94a3b8";
    ctx.lineWidth = 1.4;
    for (const p of dominatedPoints) {
      drawCross(ctx, mapX(p[0]), mapY(p[1]), 3.5);
      ctx.stroke();
    }
    ctx.restore();
  }

  const hoverItems = [];
  let specialLabels = [];

  // Draw solver series (inactive first, active on top)
  const orderedSeries = [...series].sort((a, b) => (a.isActive ? 1 : 0) - (b.isActive ? 1 : 0));
  for (const s of orderedSeries) {
    const radius = s.isActive ? 4.4 : 3.4;
    for (let i = 0; i < s.points.length; i++) {
      const p = s.points[i];
      const cx = mapX(p[0]);
      const cy = mapY(p[1]);
      const isKnee = s.isActive && i === s.kneeIdx;
      const isTopsis = s.isActive && i === s.topsisIdx;
      const isHL = s.isActive && i === highlightIdx;

      hoverItems.push({
        sx: cx,
        sy: cy,
        point: p,
        solver: s.label,
        color: s.color,
        idx: i,
        hvContrib: s.hvContribs ? s.hvContribs[i] : null,
        topsisScore: s.topsisScores ? s.topsisScores[i] : null,
        isKnee,
        isTopsis,
      });

      if (isHL) {
        ctx.save();
        ctx.beginPath();
        ctx.arc(cx, cy, 11, 0, Math.PI * 2);
        ctx.strokeStyle = "#0f172a";
        ctx.lineWidth = 2;
        ctx.stroke();
        ctx.restore();
      }

      if (!isKnee && !isTopsis) {
        ctx.save();
        ctx.beginPath();
        ctx.arc(cx, cy, radius, 0, Math.PI * 2);
        ctx.fillStyle = s.color;
        ctx.globalAlpha = s.isActive ? 0.92 : 0.62;
        ctx.fill();
        ctx.lineWidth = 1.1;
        ctx.strokeStyle = "#ffffff";
        ctx.stroke();
        ctx.restore();
      }
    }

    if (s.isActive) {
      // Draw TOPSIS diamond
      if (s.topsisIdx >= 0 && s.topsisIdx < s.points.length) {
        const pt = s.points[s.topsisIdx];
        const cx = mapX(pt[0]);
        const cy = mapY(pt[1]);
        ctx.save();
        drawDiamond(ctx, cx, cy, 7.5);
        ctx.fillStyle = "#10b981";
        ctx.fill();
        ctx.lineWidth = 1.8;
        ctx.strokeStyle = "#064e3b";
        ctx.stroke();
        ctx.restore();
        specialLabels.push({
          text: "◆ TOPSIS",
          x: cx + 10,
          y: cy + 8,
          bg: "#d1fae5",
          border: "#6ee7b7",
          fg: "#065f46",
        });
      }
      // Draw Knee star on top
      if (s.kneeIdx >= 0 && s.kneeIdx < s.points.length) {
        const pt = s.points[s.kneeIdx];
        const cx = mapX(pt[0]);
        const cy = mapY(pt[1]);
        ctx.save();
        drawStar(ctx, cx, cy, 9.2, 4.3, 5);
        ctx.fillStyle = "#f59e0b";
        ctx.fill();
        ctx.lineWidth = 1.6;
        ctx.strokeStyle = "#78350f";
        ctx.stroke();
        ctx.restore();
        const overlapOffset = s.kneeIdx === s.topsisIdx ? -26 : -24;
        specialLabels.push({
          text: "★ Knee",
          x: cx + 10,
          y: cy + overlapOffset,
          bg: "#fef3c7",
          border: "#fcd34d",
          fg: "#92400e",
        });
      }
    }
  }

  for (const lbl of specialLabels) {
    drawTagPill(ctx, lbl.text, lbl.x, lbl.y, lbl.bg, lbl.border, lbl.fg, w, h);
  }

  // Scientific 4-side box frame & inward ticks
  ctx.save();
  ctx.strokeStyle = "#1e293b";
  ctx.lineWidth = 1.25;
  ctx.strokeRect(pad.left, pad.top, pw, ph);

  ctx.fillStyle = "#334155";
  ctx.font = "500 11px ui-monospace, monospace";
  const nTicks = 5;

  // X ticks (bottom inward)
  ctx.textAlign = "center";
  ctx.textBaseline = "top";
  for (let i = 0; i <= nTicks; i++) {
    const frac = i / nTicks;
    const vx = x0 + frac * (x1 - x0);
    const px = pad.left + frac * pw;
    ctx.beginPath();
    ctx.moveTo(px, pad.top + ph);
    ctx.lineTo(px, pad.top + ph - 5);
    ctx.stroke();
    ctx.fillText(fmtAxisTick(vx), px, pad.top + ph + 6);
  }

  // Y ticks (left inward)
  ctx.textAlign = "right";
  ctx.textBaseline = "middle";
  for (let i = 0; i <= nTicks; i++) {
    const frac = i / nTicks;
    const vy = y0 + frac * (y1 - y0);
    const py = pad.top + ph - frac * ph;
    ctx.beginPath();
    ctx.moveTo(pad.left, py);
    ctx.lineTo(pad.left + 5, py);
    ctx.stroke();
    ctx.fillText(fmtAxisTick(vy), pad.left - 7, py);
  }

  // Axis labels
  ctx.fillStyle = "#0f172a";
  ctx.font = "600 12px ui-sans-serif, -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif";
  ctx.textAlign = "center";
  ctx.textBaseline = "bottom";
  ctx.fillText(`${axisLabels[0]} (${dirArrow(directions[0])})`, pad.left + pw / 2, h - 7);

  ctx.save();
  ctx.translate(15, pad.top + ph / 2);
  ctx.rotate(-Math.PI / 2);
  ctx.textAlign = "center";
  ctx.textBaseline = "top";
  ctx.fillText(`${axisLabels[1]} (${dirArrow(directions[1])})`, 0, 0);
  ctx.restore();
  ctx.restore();

  return hoverItems;
}

// ==================== 3D ROTATABLE PARETO SURFACE RENDERER ====================

function render3DScatter(canvas, config, camera) {
  const { ctx, w, h } = setupHiDPICanvas(canvas);
  ctx.clearRect(0, 0, w, h);
  ctx.fillStyle = "#ffffff";
  ctx.fillRect(0, 0, w, h);

  const {
    series,
    referenceFront,
    dominatedPoints,
    refPoint,
    axisLabels,
    directions,
    highlightIdx,
  } = config;

  // Determine 3D bounding box
  const mins = [Infinity, Infinity, Infinity];
  const maxs = [-Infinity, -Infinity, -Infinity];
  const track = (p) => {
    if (!p || p.length < 3) return;
    for (let d = 0; d < 3; d++) {
      if (p[d] < mins[d]) mins[d] = p[d];
      if (p[d] > maxs[d]) maxs[d] = p[d];
    }
  };
  for (const s of series) s.points.forEach(track);
  if (referenceFront) referenceFront.forEach(track);
  if (dominatedPoints) dominatedPoints.forEach(track);
  if (refPoint) track(refPoint);

  const bounds = [0, 1, 2].map((d) => niceBounds(mins[d], maxs[d], 0.06));
  const normCoord = (p) => [
    ((p[0] - bounds[0][0]) / (bounds[0][1] - bounds[0][0])) * 2 - 1,
    ((p[1] - bounds[1][0]) / (bounds[1][1] - bounds[1][0])) * 2 - 1,
    ((p[2] - bounds[2][0]) / (bounds[2][1] - bounds[2][0])) * 2 - 1,
  ];

  // Rotation matrix: yaw around Z (vertical up), pitch looking down from above (+pitch)
  const cosY = Math.cos(camera.yaw);
  const sinY = Math.sin(camera.yaw);
  const cosP = Math.cos(camera.pitch);
  const sinP = Math.sin(camera.pitch);

  const scale = Math.min(w, h) * 0.255 * camera.zoom;
  const cx = w * 0.52;
  const cy = h * 0.50;

  const project = (nx, ny, nz) => {
    // Rotate around vertical Z axis (objective 2)
    const rx = nx * cosY - ny * sinY;
    const ry = nx * sinY + ny * cosY;
    const rz = nz;
    // Tilt camera above horizontal (+pitch looks downward onto z=-1 floor)
    const depth = ry * cosP + rz * sinP;
    const up = -ry * sinP + rz * cosP;
    // Gentle perspective
    const dist = 5.6;
    const persp = dist / (dist - depth);
    return {
      sx: cx + rx * scale * persp,
      sy: cy - up * scale * persp,
      depth,
      persp,
    };
  };

  // Cube corners in [-1, 1]^3
  const corners = [];
  for (let ix = 0; ix < 2; ix++) {
    for (let iy = 0; iy < 2; iy++) {
      for (let iz = 0; iz < 2; iz++) {
        const nx = ix === 0 ? -1 : 1;
        const ny = iy === 0 ? -1 : 1;
        const nz = iz === 0 ? -1 : 1;
        corners.push({ nx, ny, nz, p: project(nx, ny, nz) });
      }
    }
  }
  const cIdx = (ix, iy, iz) => ix * 4 + iy * 2 + iz;

  // Draw subtle floor grid on z = -1
  ctx.save();
  ctx.strokeStyle = "#f1f5f9";
  ctx.lineWidth = 1;
  for (let k = 1; k <= 3; k++) {
    const t = -1 + (k * 2) / 4;
    const a1 = project(t, -1, -1);
    const a2 = project(t, 1, -1);
    ctx.beginPath();
    ctx.moveTo(a1.sx, a1.sy);
    ctx.lineTo(a2.sx, a2.sy);
    ctx.stroke();

    const b1 = project(-1, t, -1);
    const b2 = project(1, t, -1);
    ctx.beginPath();
    ctx.moveTo(b1.sx, b1.sy);
    ctx.lineTo(b2.sx, b2.sy);
    ctx.stroke();
  }
  ctx.restore();

  // Draw 12 cube edges (back edges lighter, front edges darker)
  const edges = [
    [cIdx(0, 0, 0), cIdx(1, 0, 0)],
    [cIdx(0, 1, 0), cIdx(1, 1, 0)],
    [cIdx(0, 0, 1), cIdx(1, 0, 1)],
    [cIdx(0, 1, 1), cIdx(1, 1, 1)],
    [cIdx(0, 0, 0), cIdx(0, 1, 0)],
    [cIdx(1, 0, 0), cIdx(1, 1, 0)],
    [cIdx(0, 0, 1), cIdx(0, 1, 1)],
    [cIdx(1, 0, 1), cIdx(1, 1, 1)],
    [cIdx(0, 0, 0), cIdx(0, 0, 1)],
    [cIdx(1, 0, 0), cIdx(1, 0, 1)],
    [cIdx(0, 1, 0), cIdx(0, 1, 1)],
    [cIdx(1, 1, 0), cIdx(1, 1, 1)],
  ];
  for (const [u, v] of edges) {
    const pu = corners[u].p;
    const pv = corners[v].p;
    const avgDepth = (pu.depth + pv.depth) * 0.5;
    ctx.save();
    ctx.strokeStyle = avgDepth < 0 ? "#cbd5e1" : "#94a3b8";
    ctx.lineWidth = avgDepth < 0 ? 1.0 : 1.15;
    ctx.beginPath();
    ctx.moveTo(pu.sx, pu.sy);
    ctx.lineTo(pv.sx, pv.sy);
    ctx.stroke();
    ctx.restore();
  }

  // Highlight outer 3 labeled axes along front-bottom X/Y and far-left Z edges
  const xStart = corners[cIdx(0, 1, 0)].p;
  const xEnd = corners[cIdx(1, 1, 0)].p;
  const yStart = corners[cIdx(1, 0, 0)].p;
  const yEnd = corners[cIdx(1, 1, 0)].p;
  const zStart = corners[cIdx(0, 1, 0)].p;
  const zEnd = corners[cIdx(0, 1, 1)].p;

  const axisDefs = [
    {
      start: xStart,
      end: xEnd,
      mid: project(0, 1.34, -1.18),
      label: `${axisLabels[0]} (${dirArrow(directions[0])})`,
      lo: bounds[0][0],
      hi: bounds[0][1],
      loLbl: project(-0.92, 1.22, -1.10),
      hiLbl: project(0.74, 1.26, -1.10),
      isVertical: false,
    },
    {
      start: yStart,
      end: yEnd,
      mid: project(1.34, 0, -1.18),
      label: `${axisLabels[1]} (${dirArrow(directions[1])})`,
      lo: bounds[1][0],
      hi: bounds[1][1],
      loLbl: project(1.22, -0.92, -1.10),
      hiLbl: project(1.26, 0.74, -1.10),
      isVertical: false,
    },
    {
      start: zStart,
      end: zEnd,
      mid: project(-1.18, 1.14, 0.05),
      label: `${axisLabels[2]} (${dirArrow(directions[2])})`,
      lo: bounds[2][0],
      hi: bounds[2][1],
      loLbl: null,
      hiLbl: project(-1.16, 1.10, 1.08),
      isVertical: true,
    },
  ];

  ctx.save();
  ctx.strokeStyle = "#334155";
  ctx.lineWidth = 1.65;
  for (const ax of axisDefs) {
    ctx.beginPath();
    ctx.moveTo(ax.start.sx, ax.start.sy);
    ctx.lineTo(ax.end.sx, ax.end.sy);
    ctx.stroke();
  }
  ctx.restore();

  // Draw HV Reference point marker & dashed projections inside box
  if (refPoint && refPoint.length >= 3) {
    const rn = normCoord(refPoint);
    const rp = project(rn[0], rn[1], rn[2]);
    const rFloor = project(rn[0], rn[1], -1);
    ctx.save();
    ctx.setLineDash([3, 3]);
    ctx.strokeStyle = "rgba(225, 29, 72, 0.42)";
    ctx.lineWidth = 1.1;
    ctx.beginPath();
    ctx.moveTo(rp.sx, rp.sy);
    ctx.lineTo(rFloor.sx, rFloor.sy);
    ctx.stroke();
    ctx.setLineDash([]);
    ctx.fillStyle = "#e11d48";
    ctx.fillRect(rp.sx - 4, rp.sy - 4, 8, 8);
    ctx.font = "600 10.5px ui-monospace, monospace";
    ctx.fillText("Ref", rp.sx + 7, rp.sy - 4);
    ctx.restore();
  }

  // Collect all 3D primitives for painter's depth sorting
  const drawList = [];

  if (referenceFront) {
    for (const p of referenceFront) {
      const n = normCoord(p);
      const pr = project(n[0], n[1], n[2]);
      drawList.push({ kind: "ref", pr });
    }
  }

  if (dominatedPoints) {
    for (const p of dominatedPoints) {
      const n = normCoord(p);
      const pr = project(n[0], n[1], n[2]);
      drawList.push({ kind: "dom", pr });
    }
  }

  const hoverItems = [];
  for (const s of series) {
    for (let i = 0; i < s.points.length; i++) {
      const p = s.points[i];
      const n = normCoord(p);
      const pr = project(n[0], n[1], n[2]);
      const isKnee = s.isActive && i === s.kneeIdx;
      const isTopsis = s.isActive && i === s.topsisIdx;
      const isHL = s.isActive && i === highlightIdx;

      drawList.push({
        kind: "pt",
        pr,
        color: s.color,
        isActive: s.isActive,
        isKnee,
        isTopsis,
        isHL,
      });

      hoverItems.push({
        sx: pr.sx,
        sy: pr.sy,
        depth: pr.depth,
        point: p,
        solver: s.label,
        color: s.color,
        idx: i,
        hvContrib: s.hvContribs ? s.hvContribs[i] : null,
        topsisScore: s.topsisScores ? s.topsisScores[i] : null,
        isKnee,
        isTopsis,
      });
    }
  }

  // Sort back-to-front by depth (smaller depth = further away)
  drawList.sort((a, b) => a.pr.depth - b.pr.depth);

  let kneePos = null;
  let topsisPos = null;

  for (const item of drawList) {
    const { sx, sy, persp } = item.pr;
    if (item.kind === "ref") {
      ctx.beginPath();
      ctx.arc(sx, sy, 2.0 * persp, 0, Math.PI * 2);
      ctx.fillStyle = "rgba(100, 116, 139, 0.28)";
      ctx.fill();
    } else if (item.kind === "dom") {
      ctx.save();
      ctx.strokeStyle = "rgba(148, 163, 184, 0.72)";
      ctx.lineWidth = 1.3;
      drawCross(ctx, sx, sy, 3.1 * persp);
      ctx.stroke();
      ctx.restore();
    } else {
      if (item.isHL) {
        ctx.save();
        ctx.beginPath();
        ctx.arc(sx, sy, 11 * persp, 0, Math.PI * 2);
        ctx.strokeStyle = "#0f172a";
        ctx.lineWidth = 2;
        ctx.stroke();
        ctx.restore();
      }
      if (item.isKnee) {
        kneePos = { sx, sy, persp };
      } else if (item.isTopsis) {
        topsisPos = { sx, sy, persp };
      } else {
        const r = (item.isActive ? 4.4 : 3.3) * Math.max(0.82, Math.min(1.22, persp));
        ctx.save();
        ctx.beginPath();
        ctx.arc(sx, sy, r, 0, Math.PI * 2);
        ctx.fillStyle = item.color;
        ctx.globalAlpha = item.isActive ? 0.92 : 0.62;
        ctx.fill();
        ctx.lineWidth = 1.0;
        ctx.strokeStyle = "#ffffff";
        ctx.stroke();
        ctx.restore();
      }
    }
  }

  // Draw TOPSIS diamond and Knee star crisp on top
  if (topsisPos) {
    ctx.save();
    drawDiamond(ctx, topsisPos.sx, topsisPos.sy, 7.8);
    ctx.fillStyle = "#10b981";
    ctx.fill();
    ctx.lineWidth = 1.8;
    ctx.strokeStyle = "#064e3b";
    ctx.stroke();
    ctx.restore();
    drawTagPill(ctx, "◆ TOPSIS", topsisPos.sx + 10, topsisPos.sy + 6, "#d1fae5", "#6ee7b7", "#065f46", w, h);
  }
  if (kneePos) {
    ctx.save();
    drawStar(ctx, kneePos.sx, kneePos.sy, 9.5, 4.4, 5);
    ctx.fillStyle = "#f59e0b";
    ctx.fill();
    ctx.lineWidth = 1.7;
    ctx.strokeStyle = "#78350f";
    ctx.stroke();
    ctx.restore();
    drawTagPill(ctx, "★ Knee", kneePos.sx + 10, kneePos.sy - 24, "#fef3c7", "#fcd34d", "#92400e", w, h);
  }

  // Axis labels & min/max endpoint numbers
  ctx.save();
  ctx.textBaseline = "middle";
  for (const ax of axisDefs) {
    ctx.font = "600 11px ui-sans-serif, -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif";
    ctx.fillStyle = "#0f172a";
    const textW = ctx.measureText(ax.label).width;
    const ly = Math.max(14, Math.min(h - 12, ax.mid.sy));
    if (ax.isVertical) {
      if (ax.mid.sx < cx) {
        ctx.textAlign = "right";
        const lx = Math.max(textW + 10, Math.min(w - 10, ax.mid.sx));
        ctx.fillText(ax.label, lx, ly);
      } else {
        ctx.textAlign = "left";
        const lx = Math.max(10, Math.min(w - textW - 10, ax.mid.sx));
        ctx.fillText(ax.label, lx, ly);
      }
    } else {
      ctx.textAlign = "center";
      const halfW = textW * 0.5 + 8;
      const lx = Math.max(halfW, Math.min(w - halfW, ax.mid.sx));
      ctx.fillText(ax.label, lx, ly);
    }

    ctx.textAlign = "center";
    ctx.font = "500 10px ui-monospace, monospace";
    ctx.fillStyle = "#64748b";
    if (ax.hiLbl) {
      const ex = Math.max(24, Math.min(w - 24, ax.hiLbl.sx));
      const ey = Math.max(12, Math.min(h - 12, ax.hiLbl.sy));
      ctx.fillText(fmtAxisTick(ax.hi), ex, ey);
    }
    if (ax.loLbl) {
      const ox = Math.max(24, Math.min(w - 24, ax.loLbl.sx));
      const oy = Math.max(12, Math.min(h - 12, ax.loLbl.sy));
      ctx.fillText(fmtAxisTick(ax.lo), ox, oy);
    }
  }
  ctx.restore();

  return hoverItems;
}

// ==================== 4D+ PARALLEL COORDINATES RENDERER ====================

function renderParallelCoordinates(canvas, config) {
  const { ctx, w, h } = setupHiDPICanvas(canvas);
  ctx.clearRect(0, 0, w, h);
  ctx.fillStyle = "#ffffff";
  ctx.fillRect(0, 0, w, h);

  const {
    front,
    dominatedPoints,
    axisLabels,
    directions,
    kneeIdx,
    topsisIdx,
    highlightIdx,
  } = config;

  const dim = axisLabels.length;
  const pad = { left: 48, right: 48, top: 58, bottom: 42 };
  const pw = w - pad.left - pad.right;
  const ph = h - pad.top - pad.bottom;

  const mins = Array(dim).fill(Infinity);
  const maxs = Array(dim).fill(-Infinity);
  const allPts = [...front, ...(dominatedPoints || [])];
  for (const p of allPts) {
    for (let d = 0; d < dim; d++) {
      if (p[d] < mins[d]) mins[d] = p[d];
      if (p[d] > maxs[d]) maxs[d] = p[d];
    }
  }
  const bounds = mins.map((lo, d) => niceBounds(lo, maxs[d], 0.06));
  const axisX = (d) => pad.left + (d / (dim - 1)) * pw;
  const valY = (v, d) => pad.top + ph - ((v - bounds[d][0]) / (bounds[d][1] - bounds[d][0])) * ph;

  // Draw dominated polylines in muted gray
  if (dominatedPoints) {
    ctx.save();
    ctx.strokeStyle = "rgba(148, 163, 184, 0.45)";
    ctx.lineWidth = 1.2;
    ctx.setLineDash([4, 3]);
    for (const p of dominatedPoints) {
      ctx.beginPath();
      for (let d = 0; d < dim; d++) {
        const x = axisX(d);
        const y = valY(p[d], d);
        if (d === 0) ctx.moveTo(x, y);
        else ctx.lineTo(x, y);
      }
      ctx.stroke();
    }
    ctx.restore();
  }

  // Draw regular Pareto front polylines
  for (let i = 0; i < front.length; i++) {
    if (i === kneeIdx || i === topsisIdx || i === highlightIdx) continue;
    const p = front[i];
    ctx.save();
    ctx.strokeStyle = "rgba(15, 118, 110, 0.55)";
    ctx.lineWidth = 1.8;
    ctx.beginPath();
    for (let d = 0; d < dim; d++) {
      const x = axisX(d);
      const y = valY(p[d], d);
      if (d === 0) ctx.moveTo(x, y);
      else ctx.lineTo(x, y);
    }
    ctx.stroke();
    ctx.restore();
  }

  const drawHighlightLine = (idx, color, width) => {
    if (idx < 0 || idx >= front.length) return;
    const p = front[idx];
    ctx.save();
    ctx.strokeStyle = color;
    ctx.lineWidth = width;
    ctx.beginPath();
    for (let d = 0; d < dim; d++) {
      const x = axisX(d);
      const y = valY(p[d], d);
      if (d === 0) ctx.moveTo(x, y);
      else ctx.lineTo(x, y);
    }
    ctx.stroke();
    for (let d = 0; d < dim; d++) {
      ctx.beginPath();
      ctx.arc(axisX(d), valY(p[d], d), 4.2, 0, Math.PI * 2);
      ctx.fillStyle = color;
      ctx.fill();
      ctx.strokeStyle = "#ffffff";
      ctx.lineWidth = 1.2;
      ctx.stroke();
    }
    ctx.restore();
  };

  drawHighlightLine(topsisIdx, "#059669", 3.0);
  drawHighlightLine(kneeIdx, "#d97706", 3.0);
  if (highlightIdx >= 0) drawHighlightLine(highlightIdx, "#0f172a", 3.2);

  // Vertical axes, ticks, and headers
  ctx.save();
  for (let d = 0; d < dim; d++) {
    const x = axisX(d);
    ctx.strokeStyle = "#1e293b";
    ctx.lineWidth = 1.4;
    ctx.beginPath();
    ctx.moveTo(x, pad.top);
    ctx.lineTo(x, pad.top + ph);
    ctx.stroke();

    ctx.fillStyle = "#0f172a";
    ctx.font = "700 11.5px ui-sans-serif, -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif";
    ctx.textAlign = "center";
    ctx.textBaseline = "bottom";
    ctx.fillText(axisLabels[d], x, pad.top - 33);

    ctx.fillStyle = "#64748b";
    ctx.font = "600 10px ui-sans-serif, sans-serif";
    ctx.fillText(dirArrow(directions[d]), x, pad.top - 19);

    ctx.fillStyle = "#334155";
    ctx.font = "500 10.5px ui-monospace, monospace";
    ctx.fillText(fmtAxisTick(bounds[d][1]), x, pad.top - 5);

    ctx.textBaseline = "top";
    ctx.fillText(fmtAxisTick(bounds[d][0]), x, pad.top + ph + 7);
  }
  ctx.restore();

  return [];
}

// ==================== HYPERVOLUME CONVERGENCE CURVE RENDERER ====================

function renderHvCurve(canvas, runs, hoverX = null) {
  const { ctx, w, h } = setupHiDPICanvas(canvas);
  ctx.clearRect(0, 0, w, h);
  ctx.fillStyle = "#ffffff";
  ctx.fillRect(0, 0, w, h);

  const pad = { left: 62, right: 24, top: 20, bottom: 48 };
  const pw = w - pad.left - pad.right;
  const ph = h - pad.top - pad.bottom;

  let maxGen = 1;
  let minHv = Infinity;
  let maxHv = -Infinity;

  for (const r of runs) {
    const hist = r.data.hv_history || [];
    if (hist.length > maxGen) maxGen = hist.length;
    for (const v of hist) {
      if (v < minHv) minHv = v;
      if (v > maxHv) maxHv = v;
    }
  }
  if (!Number.isFinite(minHv)) {
    minHv = 0;
    maxHv = 1;
  }
  const [y0, y1] = niceBounds(minHv, maxHv, 0.1);
  const mapX = (g) => pad.left + (maxGen <= 1 ? pw : (g / (maxGen - 1)) * pw);
  const mapY = (v) => pad.top + ph - ((v - y0) / (y1 - y0)) * ph;

  // Draw curves
  for (const r of runs) {
    const hist = r.data.hv_history || [];
    if (hist.length === 0) continue;
    const meta = SOLVER_META[r.solver] || SOLVER_META.nsga2;

    if (runs.length === 1) {
      ctx.save();
      ctx.beginPath();
      for (let i = 0; i < hist.length; i++) {
        const px = mapX(i);
        const py = mapY(hist[i]);
        if (i === 0) ctx.moveTo(px, py);
        else ctx.lineTo(px, py);
      }
      ctx.lineTo(mapX(hist.length - 1), pad.top + ph);
      ctx.lineTo(mapX(0), pad.top + ph);
      ctx.closePath();
      ctx.fillStyle = meta.fill;
      ctx.fill();
      ctx.restore();
    }

    ctx.save();
    ctx.strokeStyle = meta.color;
    ctx.lineWidth = r.solver === state.arenaActiveSolver || runs.length === 1 ? 2.5 : 1.9;
    ctx.lineJoin = "round";
    ctx.beginPath();
    for (let i = 0; i < hist.length; i++) {
      const px = mapX(i);
      const py = mapY(hist[i]);
      if (i === 0) ctx.moveTo(px, py);
      else ctx.lineTo(px, py);
    }
    ctx.stroke();

    // Endpoint marker
    const lastIdx = hist.length - 1;
    const ex = mapX(lastIdx);
    const ey = mapY(hist[lastIdx]);
    ctx.beginPath();
    ctx.arc(ex, ey, 3.8, 0, Math.PI * 2);
    ctx.fillStyle = meta.color;
    ctx.fill();
    ctx.strokeStyle = "#ffffff";
    ctx.lineWidth = 1.2;
    ctx.stroke();
    ctx.restore();
  }

  // Hover crosshair
  if (hoverX !== null && hoverX >= pad.left && hoverX <= pad.left + pw && maxGen > 1) {
    const genIdx = Math.max(0, Math.min(maxGen - 1, Math.round(((hoverX - pad.left) / pw) * (maxGen - 1))));
    const gx = mapX(genIdx);
    ctx.save();
    ctx.setLineDash([3, 3]);
    ctx.strokeStyle = "#64748b";
    ctx.lineWidth = 1.1;
    ctx.beginPath();
    ctx.moveTo(gx, pad.top);
    ctx.lineTo(gx, pad.top + ph);
    ctx.stroke();
    ctx.setLineDash([]);

    for (const r of runs) {
      const hist = r.data.hv_history || [];
      if (genIdx < hist.length) {
        const meta = SOLVER_META[r.solver] || SOLVER_META.nsga2;
        ctx.beginPath();
        ctx.arc(gx, mapY(hist[genIdx]), 4.5, 0, Math.PI * 2);
        ctx.fillStyle = meta.color;
        ctx.fill();
        ctx.strokeStyle = "#ffffff";
        ctx.lineWidth = 1.5;
        ctx.stroke();
      }
    }
    ctx.restore();
  }

  // 4-side box frame & inward ticks
  ctx.save();
  ctx.strokeStyle = "#1e293b";
  ctx.lineWidth = 1.25;
  ctx.strokeRect(pad.left, pad.top, pw, ph);

  ctx.fillStyle = "#334155";
  ctx.font = "500 11px ui-monospace, monospace";
  const nTicks = 5;

  ctx.textAlign = "center";
  ctx.textBaseline = "top";
  for (let i = 0; i <= nTicks; i++) {
    const frac = i / nTicks;
    const genVal = Math.round(frac * Math.max(1, maxGen - 1));
    const px = pad.left + frac * pw;
    ctx.beginPath();
    ctx.moveTo(px, pad.top + ph);
    ctx.lineTo(px, pad.top + ph - 5);
    ctx.stroke();
    ctx.fillText(String(genVal), px, pad.top + ph + 6);
  }

  ctx.textAlign = "right";
  ctx.textBaseline = "middle";
  for (let i = 0; i <= nTicks; i++) {
    const frac = i / nTicks;
    const vy = y0 + frac * (y1 - y0);
    const py = pad.top + ph - frac * ph;
    ctx.beginPath();
    ctx.moveTo(pad.left, py);
    ctx.lineTo(pad.left + 5, py);
    ctx.stroke();
    ctx.fillText(fmtAxisTick(vy), pad.left - 7, py);
  }

  ctx.fillStyle = "#0f172a";
  ctx.font = "600 12px ui-sans-serif, -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif";
  ctx.textAlign = "center";
  ctx.textBaseline = "bottom";
  ctx.fillText("Generation", pad.left + pw / 2, h - 7);

  ctx.save();
  ctx.translate(15, pad.top + ph / 2);
  ctx.rotate(-Math.PI / 2);
  ctx.textAlign = "center";
  ctx.textBaseline = "top";
  ctx.fillText("Exact Hypervolume", 0, 0);
  ctx.restore();
  ctx.restore();

  state.hvHoverMeta = { pad, pw, ph, maxGen, runs };
}

// ==================== ARENA RENDERING & LOGIC ====================

function getActiveArenaRun() {
  if (state.arenaRuns.length === 0) return null;
  return state.arenaRuns.find((r) => r.solver === state.arenaActiveSolver) || state.arenaRuns[0];
}

function renderArenaAll() {
  if (state.arenaRuns.length === 0) return;
  const activeRun = getActiveArenaRun();
  const isCompare = state.arenaRuns.length > 1;
  const d = activeRun.data;
  const pInfo = PROBLEM_INFO[d.problem] || { title: d.problem, desc: "" };

  // Update KPI or Comparison table
  if (isCompare) {
    el.kpiSingle.classList.add("hidden");
    el.compareCard.classList.remove("hidden");
    renderCompareMatrix();
  } else {
    el.compareCard.classList.add("hidden");
    el.kpiSingle.classList.remove("hidden");
    el.kpiHv.textContent = fmtNum(d.hv, 5);
    el.kpiHvSub.textContent = d.dim === 2 ? "Exact 2D Sweep" : "Exact 3D AVL";
    el.kpiIgdp.textContent = fmtNum(d.igd_plus, 5);
    el.kpiGdp.textContent = fmtNum(d.gd_plus, 5);
    el.kpiR2.textContent = fmtNum(d.r2, 5);
    el.kpiSpacing.textContent = fmtNum(d.spacing, 5);
    el.kpiFrontSize.textContent = String(d.front.length);
    el.kpiEvals.textContent = String(d.evaluations);
    el.kpiRuntime.textContent = `${activeRun.elapsedMs.toFixed(1)} ms`;
  }

  // Front canvas title & 3D controls
  el.frontPlotTitle.textContent =
    d.dim === 3 ? `3D Pareto Surface · ${pInfo.title}` : `2D Pareto Front · ${pInfo.title}`;
  el.frontPlotSub.textContent =
    d.dim === 3
      ? "Drag to rotate 3D · Scroll to zoom · Hover points for exact coordinates"
      : "Analytical reference curve (dashed) vs MoonBit solver front · Hover points to inspect";

  if (d.dim === 3) {
    el.view3dControls.classList.remove("hidden");
    el.frontStage.classList.add("draggable");
  } else {
    el.view3dControls.classList.add("hidden");
    el.frontStage.classList.remove("draggable");
  }

  // Legends
  const legendParts = state.arenaRuns.map((r) => {
    const m = SOLVER_META[r.solver] || SOLVER_META.nsga2;
    return `<span class="legend-item"><span class="legend-swatch" style="background:${m.color}"></span>${escapeHtml(m.label)} (${r.data.front.length})</span>`;
  });
  legendParts.push(
    d.dim === 2
      ? `<span class="legend-item"><span class="legend-line-dashed"></span>Reference Front</span>`
      : `<span class="legend-item"><span class="legend-swatch" style="background:rgba(100,116,139,0.4)"></span>Reference Surface</span>`
  );
  legendParts.push(`<span class="legend-item"><span class="legend-star">★</span>Knee-Point</span>`);
  legendParts.push(`<span class="legend-item"><span class="legend-diamond">◆</span>TOPSIS #1</span>`);
  el.frontLegend.innerHTML = legendParts.join("");

  el.hvLegend.innerHTML = state.arenaRuns
    .map((r) => {
      const m = SOLVER_META[r.solver] || SOLVER_META.nsga2;
      return `<span class="legend-item"><span class="legend-line" style="background:${m.color}"></span>${escapeHtml(m.label)}: <strong>${fmtNum(r.data.hv, 4)}</strong></span>`;
    })
    .join("");
  el.hvPlotRefBadge.textContent = `Ref: [${d.ref_point.map((v) => fmtAxisTick(v)).join(", ")}]`;

  // Render Front Canvas & HV Curve Canvas
  renderArenaFrontCanvas();
  renderHvCurve(el.hvCanvas, state.arenaRuns, state.hvHoverX);
  renderArenaCandidateTable();
}

function renderArenaFrontCanvas() {
  if (state.arenaRuns.length === 0) return;
  const activeRun = getActiveArenaRun();
  const d = activeRun.data;
  const series = state.arenaRuns.map((r) => {
    const m = SOLVER_META[r.solver] || SOLVER_META.nsga2;
    return {
      label: m.label,
      color: m.color,
      points: r.data.front,
      kneeIdx: r.data.knee_index,
      topsisIdx: r.data.topsis_index,
      hvContribs: r.data.hv_contributions,
      topsisScores: r.data.topsis_scores,
      isActive: r.solver === activeRun.solver,
    };
  });

  const config = {
    series,
    referenceFront: d.reference_front,
    dominatedPoints: null,
    refPoint: d.ref_point,
    axisLabels: d.axis_labels,
    directions: d.directions,
    highlightIdx: state.arenaHighlightIdx,
  };

  state.arenaHoverItems =
    d.dim === 3
      ? render3DScatter(el.frontCanvas, config, state.arenaCamera)
      : render2DScatter(el.frontCanvas, config);
}

function renderCompareMatrix() {
  const runs = state.arenaRuns;
  const totalMs = runs.reduce((acc, r) => acc + r.elapsedMs, 0);
  el.compareTotalTime.textContent = `3 solvers total: ${totalMs.toFixed(1)} ms`;

  const bestHv = Math.max(...runs.map((r) => r.data.hv));
  const bestIgdp = Math.min(...runs.map((r) => r.data.igd_plus));
  const bestGdp = Math.min(...runs.map((r) => r.data.gd_plus));
  const bestR2 = Math.min(...runs.map((r) => r.data.r2));
  const bestSp = Math.min(...runs.map((r) => r.data.spacing));

  const eps = 1e-12;
  el.compareTbody.innerHTML = runs
    .map((r) => {
      const m = SOLVER_META[r.solver] || SOLVER_META.nsga2;
      const d = r.data;
      const activeCls = r.solver === state.arenaActiveSolver ? "active-row" : "";
      return `<tr class="${activeCls}" data-solver="${r.solver}">
        <td><span class="solver-tag"><span class="legend-swatch" style="background:${m.color}"></span>${escapeHtml(m.longLabel)}</span></td>
        <td class="num ${Math.abs(d.hv - bestHv) <= eps ? "cell-best" : ""}">${fmtNum(d.hv, 5)}</td>
        <td class="num ${Math.abs(d.igd_plus - bestIgdp) <= eps ? "cell-best" : ""}">${fmtNum(d.igd_plus, 5)}</td>
        <td class="num ${Math.abs(d.gd_plus - bestGdp) <= eps ? "cell-best" : ""}">${fmtNum(d.gd_plus, 5)}</td>
        <td class="num ${Math.abs(d.r2 - bestR2) <= eps ? "cell-best" : ""}">${fmtNum(d.r2, 5)}</td>
        <td class="num ${Math.abs(d.spacing - bestSp) <= eps ? "cell-best" : ""}">${fmtNum(d.spacing, 5)}</td>
        <td class="num">${d.front.length}</td>
        <td class="num">${d.evaluations}</td>
        <td class="num">${r.elapsedMs.toFixed(1)}</td>
      </tr>`;
    })
    .join("");

  el.compareTbody.querySelectorAll("tr").forEach((tr) => {
    tr.addEventListener("click", () => {
      state.arenaActiveSolver = tr.dataset.solver;
      state.arenaHighlightIdx = -1;
      renderArenaAll();
    });
  });
}

function renderArenaCandidateTable() {
  const activeRun = getActiveArenaRun();
  if (!activeRun) return;
  const d = activeRun.data;

  // Solver switcher pills
  if (state.arenaRuns.length > 1) {
    el.candidateSolverPills.innerHTML = state.arenaRuns
      .map((r) => {
        const m = SOLVER_META[r.solver] || SOLVER_META.nsga2;
        const active = r.solver === activeRun.solver ? "active" : "";
        return `<button type="button" class="solver-pill ${active}" data-solver="${r.solver}">
          <span class="legend-swatch" style="background:${m.color}"></span>${escapeHtml(m.label)}
        </button>`;
      })
      .join("");
    el.candidateSolverPills.querySelectorAll("button").forEach((btn) => {
      btn.addEventListener("click", () => {
        state.arenaActiveSolver = btn.dataset.solver;
        state.arenaHighlightIdx = -1;
        renderArenaAll();
      });
    });
  } else {
    el.candidateSolverPills.innerHTML = "";
  }

  el.candidateCountBadge.textContent = `${d.front.length} non-dominated`;

  const objHeaders = d.axis_labels
    .map((lbl, j) => `<th class="num">${escapeHtml(lbl)} (${d.directions[j] === "max" ? "↑" : "↓"})</th>`)
    .join("");
  el.candidateThead.innerHTML = `<tr>
    <th class="num">#</th>
    ${objHeaders}
    <th class="num">Excl. HV Contrib</th>
    <th class="num">TOPSIS Score</th>
    <th>MCDM Role</th>
  </tr>`;

  const rows = d.front.map((pt, i) => ({
    idx: i,
    pt,
    hvC: d.hv_contributions ? d.hv_contributions[i] : 0,
    topsis: d.topsis_scores ? d.topsis_scores[i] : 0,
    isKnee: i === d.knee_index,
    isTopsis: i === d.topsis_index,
  }));

  const sortMode = el.tableSort.value;
  if (sortMode === "hv_desc") rows.sort((a, b) => b.hvC - a.hvC);
  else if (sortMode === "topsis_desc") rows.sort((a, b) => b.topsis - a.topsis);

  const maxHvC = Math.max(1e-12, ...rows.map((r) => r.hvC));

  el.candidateTbody.innerHTML = rows
    .map((r) => {
      const rowCls = r.isKnee ? "row-knee" : r.isTopsis ? "row-topsis" : "";
      const badges = [];
      if (r.isKnee) badges.push(`<span class="badge badge-knee">★ Knee-Point</span>`);
      if (r.isTopsis) badges.push(`<span class="badge badge-topsis">◆ TOPSIS #1</span>`);
      const hvPct = Math.max(2, Math.min(100, (r.hvC / maxHvC) * 100));
      const tpPct = Math.max(2, Math.min(100, r.topsis * 100));
      return `<tr class="${rowCls}" data-idx="${r.idx}">
        <td class="num">${r.idx + 1}</td>
        ${r.pt.map((v) => `<td class="num">${fmtNum(v, 4)}</td>`).join("")}
        <td class="num"><span class="bar-cell"><span class="mini-bar-track"><span class="mini-bar-fill" style="width:${hvPct.toFixed(1)}%"></span></span>${fmtNum(r.hvC, 5)}</span></td>
        <td class="num"><span class="bar-cell"><span class="mini-bar-track"><span class="mini-bar-fill topsis" style="width:${tpPct.toFixed(1)}%"></span></span>${fmtNum(r.topsis, 4)}</span></td>
        <td>${badges.join(" ") || '<span class="muted-note">Pareto</span>'}</td>
      </tr>`;
    })
    .join("");

  el.candidateTbody.querySelectorAll("tr").forEach((tr) => {
    tr.addEventListener("mouseenter", () => {
      state.arenaHighlightIdx = Number(tr.dataset.idx);
      renderArenaFrontCanvas();
    });
    tr.addEventListener("mouseleave", () => {
      state.arenaHighlightIdx = -1;
      renderArenaFrontCanvas();
    });
  });
}

function executeArenaRun() {
  if (!state.engine) return;
  const prob = el.problem.value;
  const solverSel = el.solver.value;
  const pop = Math.max(8, Math.min(120, parseInt(el.pop.value, 10) || 28));
  const gens = Math.max(5, Math.min(150, parseInt(el.gens.value, 10) || 30));
  const seed = Math.max(1, parseInt(el.seed.value, 10) || 2026);
  el.pop.value = String(pop);
  el.gens.value = String(gens);
  el.seed.value = String(seed);

  const info = PROBLEM_INFO[prob];
  if (info) el.problemDesc.textContent = info.desc;

  const solversToRun =
    solverSel === "compare_all" ? ["smsemoa", "nsga2", "moead_tch"] : [solverSel];

  const runs = [];
  let totalMs = 0;
  for (const sKey of solversToRun) {
    const t0 = performance.now();
    const raw = state.engine.run_benchmark(prob, sKey, pop, gens, seed);
    const dt = performance.now() - t0;
    const parsed = JSON.parse(raw);
    if (parsed.error) {
      showGlobalBanner(`MoonBit solver error (${sKey}): ${parsed.error}`, true);
      return;
    }
    runs.push({ solver: sKey, data: parsed, elapsedMs: dt });
    totalMs += dt;
  }

  hideGlobalBanner();
  state.arenaRuns = runs;
  state.arenaActiveSolver = runs[0].solver;
  state.arenaHighlightIdx = -1;
  el.runtimeBadge.textContent = `${totalMs.toFixed(1)} ms`;
  renderArenaAll();
}

// ==================== TAB 2: CUSTOM FRONT EVALUATOR ====================

function loadCustomPreset(key) {
  const preset = CUSTOM_PRESETS[key];
  if (!preset) return;
  el.customCsv.value = preset.csv;
  el.customDirs.value = preset.dirs;
  el.customRef.value = preset.ref;
}

function executeCustomEval() {
  if (!state.engine) return;
  const t0 = performance.now();
  const raw = state.engine.evaluate_custom_front(
    el.customCsv.value,
    el.customDirs.value,
    el.customRef.value
  );
  const dt = performance.now() - t0;
  const parsed = JSON.parse(raw);

  if (parsed.error) {
    el.customErrorBanner.textContent = parsed.error;
    el.customErrorBanner.classList.remove("hidden");
    return;
  }

  el.customErrorBanner.classList.add("hidden");
  state.customResult = parsed;
  state.customElapsedMs = dt;
  state.customHighlightIdx = -1;
  el.customRuntimeBadge.textContent = `${dt.toFixed(2)} ms`;
  renderCustomAll();
}

function renderCustomAll() {
  const d = state.customResult;
  if (!d) return;

  el.ckpiAlgo.textContent = d.algorithm;
  el.ckpiDim.textContent = `${d.dim}D Objective Space`;
  el.ckpiHv.textContent = fmtNum(d.hv, 5);
  el.ckpiRef.textContent = `Ref: [${d.ref_point.map((v) => fmtAxisTick(v)).join(", ")}]`;
  el.ckpiCount.textContent = `${d.front_size} / ${d.total_points}`;
  el.ckpiSpacing.textContent = fmtNum(d.spacing, 5);
  el.ckpiSpread.textContent = fmtNum(d.max_spread, 4);
  el.ckpiKnee.textContent = `Row #${d.front_indices[d.knee_index] + 1}`;
  el.ckpiTopsis.textContent = `Row #${d.front_indices[d.topsis_index] + 1}`;
  el.ckpiRuntime.textContent = `${state.customElapsedMs.toFixed(2)} ms`;

  // Plot header & controls
  if (d.dim === 2) {
    el.customPlotTitle.textContent = "2D Custom Pareto Front";
    el.customPlotSub.textContent = "Dominated inputs (×) vs exact non-dominated front (●)";
    el.customView3dControls.classList.add("hidden");
    el.customStage.classList.remove("draggable");
  } else if (d.dim === 3) {
    el.customPlotTitle.textContent = "3D Custom Pareto Front (Rotatable)";
    el.customPlotSub.textContent = "Drag to rotate 3D · Scroll to zoom · Dominated points shown as ×";
    el.customView3dControls.classList.remove("hidden");
    el.customStage.classList.add("draggable");
  } else {
    el.customPlotTitle.textContent = `${d.dim}D Parallel Coordinates View`;
    el.customPlotSub.textContent = "Exact WFG Pareto front polylines · Hover table rows to highlight";
    el.customView3dControls.classList.add("hidden");
    el.customStage.classList.remove("draggable");
  }

  el.customLegend.innerHTML = [
    `<span class="legend-item"><span class="legend-swatch" style="background:#0f766e"></span>Pareto Front (${d.front_size})</span>`,
    `<span class="legend-item"><span class="legend-swatch" style="background:#94a3b8"></span>Dominated (${d.total_points - d.front_size})</span>`,
    `<span class="legend-item"><span class="legend-star">★</span>Knee-Point</span>`,
    `<span class="legend-item"><span class="legend-diamond">◆</span>TOPSIS #1</span>`,
  ].join("");

  renderCustomCanvas();
  renderCustomTable();
}

function renderCustomCanvas() {
  const d = state.customResult;
  if (!d) return;

  const frontSet = new Set(d.front_indices);
  const dominatedPoints = d.all_points.filter((_, idx) => !frontSet.has(idx));

  if (d.dim === 2 || d.dim === 3) {
    const config = {
      series: [
        {
          label: "Custom Front",
          color: "#0f766e",
          points: d.front,
          kneeIdx: d.knee_index,
          topsisIdx: d.topsis_index,
          hvContribs: d.hv_contributions,
          topsisScores: d.topsis_scores,
          isActive: true,
        },
      ],
      referenceFront: null,
      dominatedPoints,
      refPoint: d.ref_point,
      axisLabels: d.axis_labels,
      directions: d.directions,
      highlightIdx: state.customHighlightIdx,
    };
    state.customHoverItems =
      d.dim === 3
        ? render3DScatter(el.customCanvas, config, state.customCamera)
        : render2DScatter(el.customCanvas, config);
  } else {
    state.customHoverItems = renderParallelCoordinates(el.customCanvas, {
      front: d.front,
      dominatedPoints,
      axisLabels: d.axis_labels,
      directions: d.directions,
      kneeIdx: d.knee_index,
      topsisIdx: d.topsis_index,
      highlightIdx: state.customHighlightIdx,
    });
  }
}

function renderCustomTable() {
  const d = state.customResult;
  if (!d) return;

  const rankMap = new Map();
  d.topsis_ranking.forEach(([frontIdx], rankPos) => {
    rankMap.set(frontIdx, rankPos + 1);
  });

  const objHeaders = d.axis_labels
    .map((lbl, j) => `<th class="num">${escapeHtml(lbl)} (${d.directions[j] === "max" ? "↑" : "↓"})</th>`)
    .join("");
  el.customResultThead.innerHTML = `<tr>
    <th class="num">TOPSIS Rank</th>
    <th class="num">Input Row</th>
    ${objHeaders}
    <th class="num">Excl. HV Contrib</th>
    <th class="num">TOPSIS Score</th>
    <th>Selection</th>
  </tr>`;

  const rows = d.front.map((pt, i) => ({
    frontIdx: i,
    inputRow: d.front_indices[i] + 1,
    pt,
    hvC: d.hv_contributions[i],
    topsis: d.topsis_scores[i],
    topsisRank: rankMap.get(i) || i + 1,
    isKnee: i === d.knee_index,
    isTopsis: i === d.topsis_index,
  }));

  const sortMode = el.customTableSort.value;
  if (sortMode === "topsis_desc") rows.sort((a, b) => a.topsisRank - b.topsisRank);
  else if (sortMode === "hv_desc") rows.sort((a, b) => b.hvC - a.hvC);
  else rows.sort((a, b) => a.inputRow - b.inputRow);

  const maxHvC = Math.max(1e-12, ...rows.map((r) => r.hvC));

  el.customResultTbody.innerHTML = rows
    .map((r) => {
      const rowCls = r.isKnee ? "row-knee" : r.isTopsis ? "row-topsis" : "";
      const badges = [];
      if (r.isKnee) badges.push(`<span class="badge badge-knee">★ Knee-Point</span>`);
      if (r.isTopsis) badges.push(`<span class="badge badge-topsis">◆ TOPSIS #1</span>`);
      const hvPct = Math.max(2, Math.min(100, (r.hvC / maxHvC) * 100));
      const tpPct = Math.max(2, Math.min(100, r.topsis * 100));
      return `<tr class="${rowCls}" data-fidx="${r.frontIdx}">
        <td class="num">#${r.topsisRank}</td>
        <td class="num">Row ${r.inputRow}</td>
        ${r.pt.map((v) => `<td class="num">${fmtNum(v, 4)}</td>`).join("")}
        <td class="num"><span class="bar-cell"><span class="mini-bar-track"><span class="mini-bar-fill" style="width:${hvPct.toFixed(1)}%"></span></span>${fmtNum(r.hvC, 5)}</span></td>
        <td class="num"><span class="bar-cell"><span class="mini-bar-track"><span class="mini-bar-fill topsis" style="width:${tpPct.toFixed(1)}%"></span></span>${fmtNum(r.topsis, 4)}</span></td>
        <td>${badges.join(" ") || '<span class="muted-note">Pareto</span>'}</td>
      </tr>`;
    })
    .join("");

  el.customResultTbody.querySelectorAll("tr").forEach((tr) => {
    tr.addEventListener("mouseenter", () => {
      state.customHighlightIdx = Number(tr.dataset.fidx);
      renderCustomCanvas();
    });
    tr.addEventListener("mouseleave", () => {
      state.customHighlightIdx = -1;
      renderCustomCanvas();
    });
  });
}

// ==================== INTERACTIVE CAMERA & TOOLTIP WIRING ====================

function attach3DAndTooltip(stageEl, canvasEl, tooltipEl, getItems, getAxisLabels, getCamera, is3DFn, rerenderFn) {
  let dragging = false;
  let lastX = 0;
  let lastY = 0;

  const showTooltipAt = (clientX, clientY) => {
    const rect = canvasEl.getBoundingClientRect();
    const mx = clientX - rect.left;
    const my = clientY - rect.top;
    const items = getItems();
    if (!items || items.length === 0) {
      tooltipEl.classList.add("hidden");
      return;
    }

    let best = null;
    let bestDist = 14;
    for (const it of items) {
      const dist = Math.hypot(it.sx - mx, it.sy - my);
      if (dist < bestDist) {
        bestDist = dist;
        best = it;
      }
    }

    if (!best) {
      tooltipEl.classList.add("hidden");
      return;
    }

    const labels = getAxisLabels();
    const tags = [];
    if (best.isKnee) tags.push("★ Knee");
    if (best.isTopsis) tags.push("◆ TOPSIS");
    const tagStr = tags.length > 0 ? ` · ${tags.join(" ")}` : "";

    const rowsHtml = best.point
      .map(
        (v, j) =>
          `<div class="tt-row"><span>${escapeHtml(labels[j] || `f${j + 1}`)}</span><span class="tt-val">${fmtNum(v, 4)}</span></div>`
      )
      .join("");
    const extraHtml =
      best.hvContrib !== null
        ? `<div class="tt-row"><span>Excl. HV</span><span class="tt-val">${fmtNum(best.hvContrib, 5)}</span></div>`
        : "";
    const tpHtml =
      best.topsisScore !== null
        ? `<div class="tt-row"><span>TOPSIS</span><span class="tt-val">${fmtNum(best.topsisScore, 4)}</span></div>`
        : "";

    tooltipEl.innerHTML = `<div class="tt-title"><span class="legend-swatch" style="background:${best.color}"></span>${escapeHtml(best.solver)} #${best.idx + 1}${tagStr}</div>${rowsHtml}${extraHtml}${tpHtml}`;
    tooltipEl.classList.remove("hidden");

    const ttW = tooltipEl.offsetWidth || 190;
    const ttH = tooltipEl.offsetHeight || 90;
    let tx = mx + 14;
    let ty = my - ttH / 2;
    if (tx + ttW > rect.width - 8) tx = mx - ttW - 14;
    if (ty < 8) ty = 8;
    if (ty + ttH > rect.height - 8) ty = rect.height - ttH - 8;
    tooltipEl.style.left = `${tx}px`;
    tooltipEl.style.top = `${ty}px`;
  };

  stageEl.addEventListener("pointerdown", (ev) => {
    if (!is3DFn()) return;
    dragging = true;
    lastX = ev.clientX;
    lastY = ev.clientY;
    stageEl.classList.add("dragging");
    stageEl.setPointerCapture(ev.pointerId);
    tooltipEl.classList.add("hidden");
  });

  stageEl.addEventListener("pointermove", (ev) => {
    if (dragging && is3DFn()) {
      const dx = ev.clientX - lastX;
      const dy = ev.clientY - lastY;
      lastX = ev.clientX;
      lastY = ev.clientY;
      const cam = getCamera();
      cam.yaw += dx * 0.0085;
      cam.pitch = Math.max(-1.45, Math.min(1.45, cam.pitch + dy * 0.0085));
      rerenderFn();
    } else {
      showTooltipAt(ev.clientX, ev.clientY);
    }
  });

  const endDrag = () => {
    dragging = false;
    stageEl.classList.remove("dragging");
  };
  stageEl.addEventListener("pointerup", endDrag);
  stageEl.addEventListener("pointercancel", endDrag);
  stageEl.addEventListener("pointerleave", () => {
    endDrag();
    tooltipEl.classList.add("hidden");
  });

  stageEl.addEventListener(
    "wheel",
    (ev) => {
      if (!is3DFn()) return;
      ev.preventDefault();
      const cam = getCamera();
      const factor = ev.deltaY > 0 ? 0.92 : 1.08;
      cam.zoom = Math.max(0.55, Math.min(2.2, cam.zoom * factor));
      rerenderFn();
    },
    { passive: false }
  );
}

function attachHvTooltip() {
  el.hvStage.addEventListener("pointermove", (ev) => {
    const meta = state.hvHoverMeta;
    if (!meta || meta.runs.length === 0) return;
    const rect = el.hvCanvas.getBoundingClientRect();
    const mx = ev.clientX - rect.left;
    const my = ev.clientY - rect.top;
    if (mx < meta.pad.left || mx > meta.pad.left + meta.pw) {
      state.hvHoverX = null;
      el.hvTooltip.classList.add("hidden");
      renderHvCurve(el.hvCanvas, state.arenaRuns, null);
      return;
    }

    state.hvHoverX = mx;
    renderHvCurve(el.hvCanvas, state.arenaRuns, mx);

    const genIdx = Math.max(
      0,
      Math.min(meta.maxGen - 1, Math.round(((mx - meta.pad.left) / meta.pw) * (meta.maxGen - 1)))
    );
    const rows = meta.runs
      .map((r) => {
        const m = SOLVER_META[r.solver] || SOLVER_META.nsga2;
        const val = r.data.hv_history[Math.min(genIdx, r.data.hv_history.length - 1)];
        return `<div class="tt-row"><span><span class="legend-swatch" style="background:${m.color};margin-right:5px"></span>${escapeHtml(m.label)}</span><span class="tt-val">${fmtNum(val, 5)}</span></div>`;
      })
      .join("");
    el.hvTooltip.innerHTML = `<div class="tt-title">Generation ${genIdx}</div>${rows}`;
    el.hvTooltip.classList.remove("hidden");

    const ttW = el.hvTooltip.offsetWidth || 180;
    let tx = mx + 14;
    if (tx + ttW > rect.width - 8) tx = mx - ttW - 14;
    const ty = Math.max(10, Math.min(rect.height - 95, my - 24));
    el.hvTooltip.style.left = `${tx}px`;
    el.hvTooltip.style.top = `${ty}px`;
  });

  el.hvStage.addEventListener("pointerleave", () => {
    state.hvHoverX = null;
    el.hvTooltip.classList.add("hidden");
    if (state.arenaRuns.length > 0) renderHvCurve(el.hvCanvas, state.arenaRuns, null);
  });
}

function applyCameraPreset(cam, preset) {
  if (preset === "iso" || preset === "reset") {
    cam.yaw = 0.68;
    cam.pitch = 0.44;
    cam.zoom = 1.0;
  } else if (preset === "xy") {
    cam.yaw = 0.0;
    cam.pitch = 1.54;
    cam.zoom = 1.05;
  } else if (preset === "xz") {
    cam.yaw = 0.0;
    cam.pitch = 0.02;
    cam.zoom = 1.05;
  } else if (preset === "yz") {
    cam.yaw = Math.PI / 2;
    cam.pitch = 0.02;
    cam.zoom = 1.05;
  }
}

// ==================== STATUS & BANNERS ====================

function showGlobalBanner(msg, isError = false) {
  el.globalBanner.textContent = msg;
  el.globalBanner.classList.remove("hidden");
  el.globalBanner.classList.toggle("banner-error", isError);
}

function hideGlobalBanner() {
  el.globalBanner.classList.add("hidden");
}

function setEngineStatus(kind, text) {
  el.engineStatus.classList.remove("status-loading", "status-ready", "status-error");
  el.engineStatus.classList.add(`status-${kind}`);
  el.engineStatusText.textContent = text;
}

// ==================== BOOTSTRAP ====================

function wireEvents() {
  // Tab switching
  el.tabBtns.forEach((btn) => {
    btn.addEventListener("click", () => {
      const target = btn.dataset.tab;
      state.activeTab = target;
      el.tabBtns.forEach((b) => {
        const isAct = b.dataset.tab === target;
        b.classList.toggle("active", isAct);
        b.setAttribute("aria-selected", String(isAct));
      });
      el.panelArena.classList.toggle("active", target === "arena");
      el.panelCustom.classList.toggle("active", target === "custom");

      if (target === "custom") {
        if (!state.customInitialized && state.engine) {
          state.customInitialized = true;
          executeCustomEval();
        } else if (state.customResult) {
          renderCustomCanvas();
        }
      } else if (state.arenaRuns.length > 0) {
        renderArenaFrontCanvas();
        renderHvCurve(el.hvCanvas, state.arenaRuns, null);
      }
    });
  });

  el.runBtn.addEventListener("click", executeArenaRun);
  el.problem.addEventListener("change", () => {
    const info = PROBLEM_INFO[el.problem.value];
    if (info) el.problemDesc.textContent = info.desc;
    executeArenaRun();
  });
  el.solver.addEventListener("change", executeArenaRun);
  el.tableSort.addEventListener("change", renderArenaCandidateTable);

  // 3D view presets (Arena)
  el.view3dControls.querySelectorAll("button").forEach((btn) => {
    btn.addEventListener("click", () => {
      applyCameraPreset(state.arenaCamera, btn.dataset.view);
      renderArenaFrontCanvas();
    });
  });

  // 3D view presets (Custom)
  el.customView3dControls.querySelectorAll("button").forEach((btn) => {
    btn.addEventListener("click", () => {
      applyCameraPreset(state.customCamera, btn.dataset.cview);
      renderCustomCanvas();
    });
  });

  // Custom evaluator presets & buttons
  document.querySelectorAll(".btn-chip[data-preset]").forEach((btn) => {
    btn.addEventListener("click", () => {
      loadCustomPreset(btn.dataset.preset);
      executeCustomEval();
    });
  });
  el.customEvalBtn.addEventListener("click", executeCustomEval);
  el.customTableSort.addEventListener("change", renderCustomTable);

  // Interactive 3D cameras + hover tooltips
  attach3DAndTooltip(
    el.frontStage,
    el.frontCanvas,
    el.frontTooltip,
    () => state.arenaHoverItems,
    () => (getActiveArenaRun() ? getActiveArenaRun().data.axis_labels : []),
    () => state.arenaCamera,
    () => Boolean(getActiveArenaRun() && getActiveArenaRun().data.dim === 3),
    renderArenaFrontCanvas
  );

  attach3DAndTooltip(
    el.customStage,
    el.customCanvas,
    el.customTooltip,
    () => state.customHoverItems,
    () => (state.customResult ? state.customResult.axis_labels : []),
    () => state.customCamera,
    () => Boolean(state.customResult && state.customResult.dim === 3),
    renderCustomCanvas
  );

  attachHvTooltip();

  // Responsive redraw on resize
  let resizeTimer = null;
  window.addEventListener("resize", () => {
    clearTimeout(resizeTimer);
    resizeTimer = setTimeout(() => {
      if (state.activeTab === "arena" && state.arenaRuns.length > 0) {
        renderArenaFrontCanvas();
        renderHvCurve(el.hvCanvas, state.arenaRuns, null);
      } else if (state.activeTab === "custom" && state.customResult) {
        renderCustomCanvas();
      }
    }, 60);
  });
}

async function init() {
  wireEvents();
  loadCustomPreset("tpms3d");

  try {
    const mod = await import("./pareto_engine.js");
    if (typeof mod.run_benchmark !== "function" || typeof mod.evaluate_custom_front !== "function") {
      throw new Error("pareto_engine.js loaded, but expected exports run_benchmark / evaluate_custom_front were not found.");
    }
    state.engine = mod;
    setEngineStatus("ready", "MoonBit Engine Ready");
    executeArenaRun();
  } catch (err) {
    setEngineStatus("error", "Engine Not Built");
    el.runBtn.disabled = true;
    el.customEvalBtn.disabled = true;
    showGlobalBanner(
      `Could not load ./pareto_engine.js (${err.message}). Run scripts/build-web.ps1 (or scripts/build-web.sh) and serve web/ over HTTP.`,
      true
    );
  }
}

init();
