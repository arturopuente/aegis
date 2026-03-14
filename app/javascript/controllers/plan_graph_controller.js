import { Controller } from "@hotwired/stimulus"

const NODE_COLORS = {
  Output: "#7c3aed",      // violet-600
  TableScan: "#2563eb",   // blue-600
  ScanFilter: "#d97706",  // amber-600
  Filter: "#d97706",
  InnerJoin: "#9333ea",   // purple-600
  LeftJoin: "#9333ea",
  CrossJoin: "#9333ea",
  Join: "#9333ea",
  Aggregate: "#059669",   // emerald-600
  TopN: "#ea580c",        // orange-600
  Sort: "#ea580c",
  Exchange: "#64748b",    // slate-500
  Project: "#0891b2",     // cyan-600
  Limit: "#ea580c",
  default: "#78716c"      // stone-500
}

const NODE_WIDTH = 200
const NODE_HEIGHT = 48
const VERTICAL_GAP = 40
const HORIZONTAL_GAP = 20

export default class extends Controller {
  static targets = ["svg", "canvas", "detail", "detailTitle", "detailContent", "raw"]
  static values = { plan: String }

  connect() {
    if (this.planValue) {
      try {
        this.plan = JSON.parse(this.planValue)
        this.render()
      } catch (e) {
        console.error("Failed to parse plan:", e)
      }
    }
  }

  render() {
    if (!this.plan) return

    const layout = this.layoutTree(this.plan, 0, 0)
    const svg = this.svgTarget
    const totalWidth = layout.totalWidth + 40
    const totalHeight = layout.totalHeight + 40

    svg.setAttribute("viewBox", `0 0 ${totalWidth} ${totalHeight}`)
    svg.setAttribute("width", totalWidth)
    svg.setAttribute("height", totalHeight)
    svg.innerHTML = ""

    this.drawNode(svg, this.plan, layout, 20, 20)
  }

  layoutTree(node, depth, offset) {
    if (!node.children || node.children.length === 0) {
      return {
        width: NODE_WIDTH,
        height: NODE_HEIGHT,
        totalWidth: NODE_WIDTH,
        totalHeight: NODE_HEIGHT,
        x: offset,
        y: depth * (NODE_HEIGHT + VERTICAL_GAP),
        childLayouts: []
      }
    }

    const childLayouts = []
    let currentOffset = offset
    let maxChildHeight = 0

    node.children.forEach((child, i) => {
      const childLayout = this.layoutTree(child, depth + 1, currentOffset)
      childLayouts.push(childLayout)
      currentOffset += childLayout.totalWidth + HORIZONTAL_GAP
      maxChildHeight = Math.max(maxChildHeight, childLayout.totalHeight)
    })

    const totalChildWidth = currentOffset - offset - HORIZONTAL_GAP
    const totalWidth = Math.max(NODE_WIDTH, totalChildWidth)
    const x = offset + (totalWidth - NODE_WIDTH) / 2
    const y = depth * (NODE_HEIGHT + VERTICAL_GAP)

    return {
      width: NODE_WIDTH,
      height: NODE_HEIGHT,
      totalWidth: totalWidth,
      totalHeight: y + NODE_HEIGHT + VERTICAL_GAP + maxChildHeight,
      x: x,
      y: y,
      childLayouts: childLayouts
    }
  }

  drawNode(svg, node, layout, offsetX, offsetY) {
    const x = layout.x + offsetX
    const y = layout.y + offsetY
    const color = NODE_COLORS[node.type] || NODE_COLORS.default

    // Draw edges to children
    layout.childLayouts.forEach((childLayout, i) => {
      const child = node.children[i]
      const cx = childLayout.x + offsetX + NODE_WIDTH / 2
      const cy = childLayout.y + offsetY

      const line = document.createElementNS("http://www.w3.org/2000/svg", "line")
      line.setAttribute("x1", x + NODE_WIDTH / 2)
      line.setAttribute("y1", y + NODE_HEIGHT)
      line.setAttribute("x2", cx)
      line.setAttribute("y2", cy)
      line.setAttribute("stroke", "#d6d3d1")
      line.setAttribute("stroke-width", "2")
      svg.appendChild(line)

      this.drawNode(svg, child, childLayout, offsetX, offsetY)
    })

    // Draw node rect
    const rect = document.createElementNS("http://www.w3.org/2000/svg", "rect")
    rect.setAttribute("x", x)
    rect.setAttribute("y", y)
    rect.setAttribute("width", NODE_WIDTH)
    rect.setAttribute("height", NODE_HEIGHT)
    rect.setAttribute("rx", "6")
    rect.setAttribute("fill", "#fafaf9")
    rect.setAttribute("stroke", color)
    rect.setAttribute("stroke-width", "1.5")
    rect.setAttribute("class", "cursor-pointer")
    rect.addEventListener("click", () => this.showNodeDetail(node))
    svg.appendChild(rect)

    // Draw type label
    const text = document.createElementNS("http://www.w3.org/2000/svg", "text")
    text.setAttribute("x", x + NODE_WIDTH / 2)
    text.setAttribute("y", y + 20)
    text.setAttribute("text-anchor", "middle")
    text.setAttribute("fill", color)
    text.setAttribute("font-size", "12")
    text.setAttribute("font-weight", "600")
    text.setAttribute("font-family", "ui-monospace, monospace")
    text.textContent = node.type
    svg.appendChild(text)

    // Draw estimated rows
    if (node.estimated_rows != null) {
      const rowText = document.createElementNS("http://www.w3.org/2000/svg", "text")
      rowText.setAttribute("x", x + NODE_WIDTH / 2)
      rowText.setAttribute("y", y + 36)
      rowText.setAttribute("text-anchor", "middle")
      rowText.setAttribute("fill", "#78716c")
      rowText.setAttribute("font-size", "10")
      rowText.setAttribute("font-family", "ui-monospace, monospace")
      rowText.textContent = `~${this.formatNumber(node.estimated_rows)} rows`
      svg.appendChild(rowText)
    }
  }

  showNodeDetail(node) {
    if (!this.hasDetailTarget) return

    this.detailTarget.classList.remove("hidden")
    this.detailTitleTarget.textContent = node.type
    this.detailContentTarget.innerHTML = `
      ${node.detail ? `<div><span class="text-stone-400">Detail:</span> ${this.escapeHtml(node.detail)}</div>` : ""}
      ${node.estimated_rows != null ? `<div><span class="text-stone-400">Est. rows:</span> ${this.formatNumber(node.estimated_rows)}</div>` : ""}
      ${node.columns?.length ? `<div><span class="text-stone-400">Columns:</span> ${node.columns.join(", ")}</div>` : ""}
      <div><span class="text-stone-400">Children:</span> ${node.children?.length || 0}</div>
    `
  }

  toggleRaw() {
    if (this.hasRawTarget && this.hasCanvasTarget) {
      this.rawTarget.classList.toggle("hidden")
      this.canvasTarget.classList.toggle("hidden")
    }
  }

  formatNumber(n) {
    if (n >= 1_000_000_000) return `${(n / 1_000_000_000).toFixed(1)}B`
    if (n >= 1_000_000) return `${(n / 1_000_000).toFixed(1)}M`
    if (n >= 1_000) return `${(n / 1_000).toFixed(1)}K`
    return n.toString()
  }

  escapeHtml(str) {
    const div = document.createElement("div")
    div.textContent = str
    return div.innerHTML
  }
}
