// Window size breakpoints and fold crease projection (in vp).

export interface Rect {
  left: number;
  top: number;
  width: number;
  height: number;
}

export class Hinge {
  x: number = 0;
  y: number = 0;
  width: number = 0;
  height: number = 0;
}

export type Breakpoint = 'compact' | 'medium' | 'expanded';
export type FoldPosture = 'flat' | 'verticalFold' | 'tabletop';

export interface AdaptiveLayoutMetrics {
  breakpoint: Breakpoint;
  posture: FoldPosture;
  showSidebar: boolean;
  showRail: boolean;
  showSplitDetail: boolean;
  sidebarWidth: number;
  primaryWidth: number;
  hingeGap: number;
  topPaneHeight: number;
  horizontalHingeGap: number;
}

export const COMPACT_MAX_WIDTH: number = 600;
export const EXPANDED_MIN_WIDTH: number = 840;
export const SIDEBAR_WIDTH: number = 228;
export const RAIL_WIDTH: number = 68;
export const MIN_PANE_WIDTH: number = 260;
export const MIN_TABLETOP_HALF_HEIGHT: number = 210;

export function projectHinge(content: Rect, creases: Rect[], density: number): Hinge {
  const hinge = new Hinge();
  const safeDensity = density > 0 ? density : 1;
  let best = 0;
  for (let i = 0; i < creases.length; i++) {
    const r = creases[i];
    const vertical = r.height > r.width;
    const x = r.left - content.left;
    const y = r.top - content.top;
    const before = vertical ? x : y;
    const after = vertical ? content.width - x - r.width : content.height - y - r.height;
    // Split-screen windows may sit entirely on one side of the crease.
    if (
      vertical
        ? y >= content.height || y + r.height <= 0
        : x >= content.width || x + r.width <= 0
    ) {
      continue;
    }
    const score = Math.min(before, after);
    if (score <= best) {
      continue;
    }
    best = score;
    hinge.x = vertical ? x / safeDensity : 0;
    hinge.width = vertical ? Math.max(1, r.width / safeDensity) : 0;
    hinge.y = vertical ? 0 : y / safeDensity;
    hinge.height = vertical ? 0 : Math.max(1, r.height / safeDensity);
  }
  return hinge;
}

export function classifyBreakpoint(widthVp: number): Breakpoint {
  if (widthVp >= EXPANDED_MIN_WIDTH) {
    return 'expanded';
  }
  if (widthVp >= COMPACT_MAX_WIDTH) {
    return 'medium';
  }
  return 'compact';
}

export function computeAdaptiveLayout(
  widthVp: number,
  heightVp: number,
  hingeX: number,
  hingeY: number,
  hingeWidth: number,
  hingeHeight: number,
  isHalfFolded: boolean
): AdaptiveLayoutMetrics {
  const breakpoint = classifyBreakpoint(widthVp);

  // Horizontal fold crease (tabletop mode on flip/foldable devices when half-folded)
  const hasHorizontalCrease =
    isHalfFolded &&
    hingeHeight > 0 &&
    hingeY >= MIN_TABLETOP_HALF_HEIGHT &&
    heightVp - (hingeY + hingeHeight) >= MIN_TABLETOP_HALF_HEIGHT;

  if (hasHorizontalCrease) {
    return {
      breakpoint,
      posture: 'tabletop',
      showSidebar: false,
      showRail: false,
      showSplitDetail: false,
      sidebarWidth: 0,
      primaryWidth: widthVp,
      hingeGap: 0,
      topPaneHeight: hingeY,
      horizontalHingeGap: Math.max(8, hingeHeight),
    };
  }

  // Vertical fold crease splitting the window into two usable halves
  const hasVerticalCrease =
    hingeWidth > 0 &&
    hingeX >= MIN_PANE_WIDTH &&
    widthVp - (hingeX + hingeWidth) >= MIN_PANE_WIDTH;

  if (breakpoint === 'compact') {
    return {
      breakpoint,
      posture: 'flat',
      showSidebar: false,
      showRail: false,
      showSplitDetail: false,
      sidebarWidth: 0,
      primaryWidth: widthVp,
      hingeGap: 0,
      topPaneHeight: 0,
      horizontalHingeGap: 0,
    };
  }

  if (breakpoint === 'medium') {
    const railWidth = RAIL_WIDTH;
    const availableAfterRail = Math.max(0, widthVp - railWidth);
    if (hasVerticalCrease && hingeX - railWidth >= MIN_PANE_WIDTH) {
      return {
        breakpoint,
        posture: 'verticalFold',
        showSidebar: false,
        showRail: true,
        showSplitDetail: true,
        sidebarWidth: railWidth,
        primaryWidth: Math.floor(hingeX - railWidth),
        hingeGap: Math.max(8, Math.ceil(hingeWidth)),
        topPaneHeight: 0,
        horizontalHingeGap: 0,
      };
    }
    const primaryWidth = Math.max(MIN_PANE_WIDTH, Math.floor(availableAfterRail * 0.54));
    return {
      breakpoint,
      posture: 'flat',
      showSidebar: false,
      showRail: true,
      showSplitDetail: true,
      sidebarWidth: railWidth,
      primaryWidth,
      hingeGap: 1,
      topPaneHeight: 0,
      horizontalHingeGap: 0,
    };
  }

  // Expanded (tablet landscape / tri-fold / wide desktop window): 3-column layout
  const sidebarWidth = SIDEBAR_WIDTH;
  const remaining = Math.max(0, widthVp - sidebarWidth);
  if (
    hasVerticalCrease &&
    hingeX - sidebarWidth >= MIN_PANE_WIDTH &&
    widthVp - (hingeX + hingeWidth) >= MIN_PANE_WIDTH
  ) {
    return {
      breakpoint,
      posture: 'verticalFold',
      showSidebar: true,
      showRail: false,
      showSplitDetail: true,
      sidebarWidth,
      primaryWidth: Math.floor(hingeX - sidebarWidth),
      hingeGap: Math.max(8, Math.ceil(hingeWidth)),
      topPaneHeight: 0,
      horizontalHingeGap: 0,
    };
  }

  const primaryWidth = Math.max(320, Math.min(480, Math.floor(remaining * 0.48)));
  return {
    breakpoint,
    posture: 'flat',
    showSidebar: true,
    showRail: false,
    showSplitDetail: true,
    sidebarWidth,
    primaryWidth,
    hingeGap: 1,
    topPaneHeight: 0,
    horizontalHingeGap: 0,
  };
}
