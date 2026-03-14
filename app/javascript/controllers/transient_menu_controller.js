import { Controller } from "@hotwired/stimulus";

const MENUS = {
  q: {
    label: "Query",
    items: [
      { key: "r", label: "Run", action: "run" },
      { key: "e", label: "Explain", action: "explain" },
      { key: "c", label: "CTAS", action: "ctas" },
      { key: "u", label: "UNLOAD", action: "unload" },
      { key: "p", label: "Parameterize", action: "parameterize" },
      { key: "s", label: "Schedule", action: "schedule" },
    ],
  },
  t: {
    label: "Table",
    items: [
      { key: "d", label: "Describe", action: "describe-table" },
      { key: "p", label: "Partitions", action: "show-partitions" },
      { key: "s", label: "Stats", action: "table-stats" },
      { key: "r", label: "Repair", action: "repair-table" },
      { key: "a", label: "Analyze", action: "analyze-table" },
    ],
  },
  r: {
    label: "Result",
    items: [
      { key: "p", label: "Pivot", action: "pivot" },
      { key: "x", label: "Export", action: "export" },
      { key: "m", label: "Materialize", action: "materialize" },
      { key: "d", label: "Diff", action: "diff" },
      { key: "c", label: "Chart", action: "chart" },
      { key: "v", label: "Save to DuckDB", action: "save-duckdb" },
    ],
  },
  w: {
    label: "Workgroup",
    items: [
      { key: "s", label: "Switch", action: "switch-workgroup" },
      { key: "$", label: "Spend", action: "workgroup-spend" },
      { key: "l", label: "List running", action: "list-running" },
      { key: "k", label: "Kill query", action: "kill-query" },
    ],
  },
  h: {
    label: "History",
    items: [
      { key: "s", label: "Search", action: "search-history" },
      { key: "f", label: "Filter by cost", action: "filter-cost" },
      { key: "d", label: "Diff with current", action: "diff-current" },
    ],
  },
};

export default class extends Controller {
  static targets = ["overlay"];

  connect() {
    this.activeMenu = null;
    this.handleKeydown = this.onKeydown.bind(this);
    document.addEventListener("keydown", this.handleKeydown);
  }

  disconnect() {
    document.removeEventListener("keydown", this.handleKeydown);
    this.dismiss();
  }

  onKeydown(event) {
    // Ignore when typing in inputs or Monaco is focused
    if (this.isInputFocused()) return;

    // Never intercept modified keys (Cmd+R, Ctrl+R, etc.)
    if (event.metaKey || event.ctrlKey || event.altKey) return;

    // Escape dismisses active menu
    if (event.key === "Escape" && this.activeMenu) {
      event.preventDefault();
      this.dismiss();
      return;
    }

    // ? shows help
    if (event.key === "?" && !this.activeMenu) {
      event.preventDefault();
      this.showHelp();
      return;
    }

    // If menu is active, handle sub-key
    if (this.activeMenu) {
      const menu = MENUS[this.activeMenu];
      const item = menu.items.find((i) => i.key === event.key);
      if (item) {
        event.preventDefault();
        this.dismiss();
        this.dispatch(item.action);
      }
      return;
    }

    // Open a menu
    if (MENUS[event.key]) {
      event.preventDefault();
      this.showMenu(event.key);
    }
  }

  showMenu(key) {
    this.activeMenu = key;
    const menu = MENUS[key];
    const overlay = this.overlayTarget;

    overlay.innerHTML = `
      <div class="fixed inset-0 z-40" data-action="click->transient-menu#dismiss"></div>
      <div class="fixed bottom-12 left-1/2 -translate-x-1/2 z-50 bg-white border border-stone-200 rounded-lg shadow-xl p-3 min-w-[280px]">
        <div class="text-xs text-stone-500 font-semibold mb-2">${menu.label}</div>
        <div class="space-y-0.5">
          ${menu.items
            .map(
              (item) => `
            <div class="flex items-center gap-3 px-2 py-1 rounded hover:bg-stone-100 cursor-pointer"
                 data-action="click->transient-menu#executeAction"
                 data-menu-action="${item.action}">
              <kbd class="text-[11px] font-mono bg-stone-100 px-1.5 py-0.5 rounded text-amber-700 min-w-[20px] text-center">${item.key}</kbd>
              <span class="text-xs text-stone-700">${item.label}</span>
            </div>
          `,
            )
            .join("")}
        </div>
        <div class="mt-2 pt-2 border-t border-stone-200 text-[10px] text-stone-400">ESC to dismiss</div>
      </div>`;
    overlay.classList.remove("hidden");
  }

  showHelp() {
    const overlay = this.overlayTarget;
    const allBindings = Object.entries(MENUS)
      .map(
        ([key, menu]) => `
      <div class="mb-3">
        <div class="flex items-center gap-2 mb-1">
          <kbd class="text-[11px] font-mono bg-stone-100 px-1.5 py-0.5 rounded text-amber-700">${key}</kbd>
          <span class="text-xs text-stone-700 font-semibold">${menu.label}</span>
        </div>
        <div class="pl-6 space-y-0.5">
          ${menu.items
            .map(
              (item) =>
                `<div class="flex items-center gap-2">
              <kbd class="text-[10px] font-mono text-stone-500">${item.key}</kbd>
              <span class="text-[10px] text-stone-500">${item.label}</span>
            </div>`,
            )
            .join("")}
        </div>
      </div>
    `,
      )
      .join("");

    overlay.innerHTML = `
      <div class="fixed inset-0 z-40 bg-stone-900/20" data-action="click->transient-menu#dismiss"></div>
      <div class="fixed top-1/2 left-1/2 -translate-x-1/2 -translate-y-1/2 z-50 bg-white border border-stone-200 rounded-lg shadow-xl p-4 max-w-lg max-h-[80vh] overflow-y-auto">
        <div class="text-xs text-stone-700 font-semibold mb-3">Keyboard Shortcuts</div>
        <div class="grid grid-cols-2 gap-x-6">${allBindings}</div>
        <div class="mt-3 pt-2 border-t border-stone-200 space-y-0.5">
          <div class="flex items-center gap-2">
            <kbd class="text-[10px] font-mono text-stone-500">Cmd+K</kbd>
            <span class="text-[10px] text-stone-500">Command palette</span>
          </div>
          <div class="flex items-center gap-2">
            <kbd class="text-[10px] font-mono text-stone-500">Cmd+Enter</kbd>
            <span class="text-[10px] text-stone-500">Run query</span>
          </div>
        </div>
        <div class="mt-2 pt-2 border-t border-stone-200 text-[10px] text-stone-400">ESC to dismiss</div>
      </div>`;
    overlay.classList.remove("hidden");
    this.activeMenu = "?";
  }

  executeAction(event) {
    const action = event.currentTarget.dataset.menuAction;
    this.dismiss();
    this.dispatch(action);
  }

  dismiss() {
    this.activeMenu = null;
    if (this.hasOverlayTarget) {
      this.overlayTarget.innerHTML = "";
      this.overlayTarget.classList.add("hidden");
    }
  }

  isInputFocused() {
    const active = document.activeElement;
    if (!active) return false;
    const tag = active.tagName.toLowerCase();
    if (tag === "input" || tag === "textarea" || tag === "select") return true;
    // Monaco editor uses a textarea internally
    if (active.closest(".monaco-editor")) return true;
    return false;
  }
}
