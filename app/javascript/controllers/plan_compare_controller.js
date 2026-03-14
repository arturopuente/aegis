import { Controller } from "@hotwired/stimulus"

const NODE_COLORS = {
  Output: "#a78bfa", TableScan: "#60a5fa", ScanFilter: "#fbbf24", Filter: "#fbbf24",
  InnerJoin: "#c084fc", LeftJoin: "#c084fc", Join: "#c084fc", Aggregate: "#34d399",
  TopN: "#fb923c", Sort: "#fb923c", Exchange: "#94a3b8", Project: "#67e8f9",
  default: "#a1a1aa"
}

const NODE_WIDTH = 160
const NODE_HEIGHT = 40
const VERTICAL_GAP = 30
const HORIZONTAL_GAP = 16

export default class extends Controller {
  static targets = ["svgA", "svgB"]
  static values = { planA: String, planB: String, diff: String }

  connect() {
    try {
      this.planA = JSON.parse(this.planAValue)
      this.planB = JSON.parse(this.planBValue)
      this.diff = JSON.parse(this.diffValue)
      this.renderBoth()
    } catch (e) {
      console.error("Failed to parse plans:", e)
    }
  }

  renderBoth() {
    this.renderPlan(this.svgATarget, this.planA, "a")
    this.renderPlan(this.svgBTarget, this.planB, "b")
  }

  renderPlan(svg, plan, side) {
    if (!plan) return

    const layout = this.layoutTree(plan, 0, 0)
    const totalWidth = layout.totalWidth + 40
    const totalHeight = layout.totalHeight + 40

    svg.setAttribute("viewBox", `0 0 ${totalWidth} ${totalHeight}`)
    svg.setAttribute("width", totalWidth)
    svg.setAttribute("height", totalHeight)
    svg.innerHTML = ""

    this.drawNode(svg, plan, layout, 20, 20, side)
  }

  layoutTree(node, depth, offset) {
    if (!node.children || node.children.length === 0) {
      return { width: NODE_WIDTH, height: NODE_HEIGHT, totalWidth: NODE_WIDTH,
        totalHeight: NODE_HEIGHT, x: offset, y: depth * (NODE_HEIGHT + VERTICAL_GAP), childLayouts: [] }
    }

    const childLayouts = []
    let currentOffset = offset
    let maxChildHeight = 0

    node.children.forEach(child => {
      const cl = this.layoutTree(child, depth + 1, currentOffset)
      childLayouts.push(cl)
      currentOffset += cl.totalWidth + HORIZONTAL_GAP
      maxChildHeight = Math.max(maxChildHeight, cl.totalHeight)
    })

    const totalChildWidth = currentOffset - offset - HORIZONTAL_GAP
    const totalWidth = Math.max(NODE_WIDTH, totalChildWidth)
    return { width: NODE_WIDTH, height: NODE_HEIGHT, totalWidth,
      totalHeight: depth * (NODE_HEIGHT + VERTICAL_GAP) + NODE_HEIGHT + VERTICAL_GAP + maxChildHeight,
      x: offset + (totalWidth - NODE_WIDTH) / 2,
      y: depth * (NODE_HEIGHT + VERTICAL_GAP), childLayouts }
  }

  drawNode(svg, node, layout, offsetX, offsetY, side) {
    const x = layout.x + offsetX
    const y = layout.y + offsetY
    const color = NODE_COLORS[node.type] || NODE_COLORS.default

    // Check if this node has a diff
    const nodeDiff = this.diff?.differences?.find(d =>
      d.node_type === node.type || d.from === node.type || d.to === node.type)
    const diffColor = nodeDiff ? (
      nodeDiff.type === "added" ? "#34d399" :
      nodeDiff.type === "removed" ? "#f87171" :
      "#fbbf24") : null

    layout.childLayouts.forEach((cl, i) => {
      const child = node.children[i]
      const line = document.createElementNS("http://www.w3.org/2000/svg", "line")
      line.setAttribute("x1", x + NODE_WIDTH / 2)
      line.setAttribute("y1", y + NODE_HEIGHT)
      line.setAttribute("x2", cl.x + offsetX + NODE_WIDTH / 2)
      line.setAttribute("y2", cl.y + offsetY)
      line.setAttribute("stroke", "#3f3f46")
      line.setAttribute("stroke-width", "1.5")
      svg.appendChild(line)
      this.drawNode(svg, child, cl, offsetX, offsetY, side)
    })

    const rect = document.createElementNS("http://www.w3.org/2000/svg", "rect")
    rect.setAttribute("x", x)
    rect.setAttribute("y", y)
    rect.setAttribute("width", NODE_WIDTH)
    rect.setAttribute("height", NODE_HEIGHT)
    rect.setAttribute("rx", "5")
    rect.setAttribute("fill", diffColor ? `${diffColor}15` : "#27272a")
    rect.setAttribute("stroke", diffColor || color)
    rect.setAttribute("stroke-width", diffColor ? "2" : "1")
    svg.appendChild(rect)

    const text = document.createElementNS("http://www.w3.org/2000/svg", "text")
    text.setAttribute("x", x + NODE_WIDTH / 2)
    text.setAttribute("y", y + 17)
    text.setAttribute("text-anchor", "middle")
    text.setAttribute("fill", diffColor || color)
    text.setAttribute("font-size", "11")
    text.setAttribute("font-weight", "600")
    text.setAttribute("font-family", "ui-monospace, monospace")
    text.textContent = node.type
    svg.appendChild(text)

    if (node.estimated_rows != null) {
      const rt = document.createElementNS("http://www.w3.org/2000/svg", "text")
      rt.setAttribute("x", x + NODE_WIDTH / 2)
      rt.setAttribute("y", y + 32)
      rt.setAttribute("text-anchor", "middle")
      rt.setAttribute("fill", "#71717a")
      rt.setAttribute("font-size", "9")
      rt.setAttribute("font-family", "ui-monospace, monospace")
      rt.textContent = `~${this.fmt(node.estimated_rows)} rows`
      svg.appendChild(rt)
    }
  }

  fmt(n) {
    if (n >= 1e9) return `${(n / 1e9).toFixed(1)}B`
    if (n >= 1e6) return `${(n / 1e6).toFixed(1)}M`
    if (n >= 1e3) return `${(n / 1e3).toFixed(1)}K`
    return n.toString()
  }
}
