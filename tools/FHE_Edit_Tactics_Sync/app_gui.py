"""Native tkinter GUI for FHE Edit Tactics Sync."""

from __future__ import annotations

import os
import queue
import threading
import tkinter as tk
from pathlib import Path
from tkinter import filedialog, messagebox, scrolledtext, ttk
from typing import Optional

from sync_edit_tactics import app_dir, run_sync


class TacticsSyncGUI:
    def __init__(self, root: tk.Tk, initial_edit: Optional[str] = None):
        self.root = root
        self.root.title("FHE Edit Tactics Sync (FL26 / FL27 / Steam PES 2021)")
        self.root.geometry("820x620")
        self.root.minsize(720, 520)

        self.log_q: queue.Queue = queue.Queue()
        self.stop_event = threading.Event()
        self.worker: Optional[threading.Thread] = None

        self.edit_var = tk.StringVar(value=initial_edit or "")
        self.out_var = tk.StringVar(value="")
        self.key_var = tk.StringVar(value="")
        self.season_var = tk.StringVar(value="2025")
        self.leagues_var = tk.StringVar(value="top5")
        self.since_var = tk.StringVar(value="")
        self.until_var = tk.StringVar(value="")
        self.matches_var = tk.StringVar(value="10")
        self.teams_var = tk.StringVar(value="")
        self.export_fhe_var = tk.BooleanVar(value=True)
        self.status_var = tk.StringVar(value="Ready — pick an EDIT00000000 file to begin.")

        self._build_ui()
        self.root.after(100, self._drain_queue)

    def _build_ui(self) -> None:
        pad = {"padx": 8, "pady": 4}
        frm = ttk.Frame(self.root, padding=10)
        frm.pack(fill=tk.BOTH, expand=True)

        # File pickers
        files = ttk.LabelFrame(frm, text="EDIT File & Key", padding=8)
        files.pack(fill=tk.X, pady=(0, 8))
        files.columnconfigure(1, weight=1)

        ttk.Label(files, text="EDIT00000000:").grid(row=0, column=0, sticky=tk.W, **pad)
        ttk.Entry(files, textvariable=self.edit_var).grid(row=0, column=1, sticky=tk.EW, **pad)
        ttk.Button(files, text="Browse...", command=self._browse_edit).grid(row=0, column=2, **pad)

        ttk.Label(files, text="Output EDIT (opt):").grid(row=1, column=0, sticky=tk.W, **pad)
        ttk.Entry(files, textvariable=self.out_var).grid(row=1, column=1, sticky=tk.EW, **pad)
        ttk.Button(files, text="Save As...", command=self._browse_out).grid(row=1, column=2, **pad)

        ttk.Label(files, text="Key File (auto):").grid(row=2, column=0, sticky=tk.W, **pad)
        ttk.Entry(files, textvariable=self.key_var).grid(row=2, column=1, sticky=tk.EW, **pad)
        ttk.Button(files, text="Browse...", command=self._browse_key).grid(row=2, column=2, **pad)

        # Options
        opts = ttk.LabelFrame(frm, text="Season, Time Period & Scope", padding=8)
        opts.pack(fill=tk.X, pady=(0, 8))
        for c in (1, 3, 5):
            opts.columnconfigure(c, weight=1)

        ttk.Label(opts, text="Season year:").grid(row=0, column=0, sticky=tk.W, **pad)
        ttk.Combobox(
            opts, textvariable=self.season_var, values=["2026", "2025", "2024", "2023", "2022", "2021", "2020", "2019"], width=8
        ).grid(row=0, column=1, sticky=tk.W, **pad)

        ttk.Label(opts, text="Leagues:").grid(row=0, column=2, sticky=tk.W, **pad)
        ttk.Combobox(
            opts, textvariable=self.leagues_var, values=["top5", "euro", "all", "eng.1", "esp.1", "ita.1", "ger.1", "fra.1"], width=14
        ).grid(row=0, column=3, sticky=tk.EW, **pad)

        ttk.Label(opts, text="Matches/team:").grid(row=0, column=4, sticky=tk.W, **pad)
        ttk.Spinbox(opts, from_=2, to=30, textvariable=self.matches_var, width=6).grid(row=0, column=5, sticky=tk.W, **pad)

        ttk.Label(opts, text="Since (YYYY-MM-DD):").grid(row=1, column=0, sticky=tk.W, **pad)
        ttk.Entry(opts, textvariable=self.since_var, width=12).grid(row=1, column=1, sticky=tk.EW, **pad)

        ttk.Label(opts, text="Until (YYYY-MM-DD):").grid(row=1, column=2, sticky=tk.W, **pad)
        ttk.Entry(opts, textvariable=self.until_var, width=12).grid(row=1, column=3, sticky=tk.EW, **pad)

        ttk.Checkbutton(opts, text="Export FHE teams.txt + presets.txt", variable=self.export_fhe_var).grid(
            row=1, column=4, columnspan=2, sticky=tk.W, **pad
        )

        ttk.Label(opts, text="Team filter (opt):").grid(row=2, column=0, sticky=tk.W, **pad)
        ttk.Entry(opts, textvariable=self.teams_var).grid(row=2, column=1, columnspan=5, sticky=tk.EW, **pad)

        # Action bar
        btns = ttk.Frame(frm)
        btns.pack(fill=tk.X, pady=(0, 8))
        self.btn_sync = ttk.Button(btns, text="Sync EDIT & Export", command=lambda: self._start(dry_run=False))
        self.btn_sync.pack(side=tk.LEFT, padx=(0, 6))
        self.btn_dry = ttk.Button(btns, text="Preview (Dry Run)", command=lambda: self._start(dry_run=True))
        self.btn_dry.pack(side=tk.LEFT, padx=(0, 6))
        self.btn_stop = ttk.Button(btns, text="Stop", command=self._stop, state=tk.DISABLED)
        self.btn_stop.pack(side=tk.LEFT, padx=(0, 6))
        ttk.Button(btns, text="Open Output Folder", command=self._open_out).pack(side=tk.RIGHT)

        # Progress bar
        self.prog = ttk.Progressbar(frm, mode="determinate")
        self.prog.pack(fill=tk.X, pady=(0, 4))
        ttk.Label(frm, textvariable=self.status_var).pack(anchor=tk.W, pady=(0, 4))

        # Log view
        self.log_box = scrolledtext.ScrolledText(frm, wrap=tk.WORD, height=16, font=("Consolas", 9), state=tk.DISABLED)
        self.log_box.pack(fill=tk.BOTH, expand=True)

    def _browse_edit(self) -> None:
        p = filedialog.askopenfilename(title="Select EDIT00000000")
        if p:
            self.edit_var.set(p)
            if not self.out_var.get():
                self.out_var.set(str(Path(p).with_name(Path(p).name + ".tactics-synced")))

    def _browse_out(self) -> None:
        p = filedialog.asksaveasfilename(title="Save synced EDIT file as", initialfile="EDIT00000000")
        if p:
            self.out_var.set(p)

    def _browse_key(self) -> None:
        p = filedialog.askopenfilename(title="Optional master key (FL_key.bin)")
        if p:
            self.key_var.set(p)

    def _open_out(self) -> None:
        out_dir = app_dir() / "out"
        out_dir.mkdir(parents=True, exist_ok=True)
        os.startfile(str(out_dir))

    def _append_log(self, text: str) -> None:
        self.log_box.configure(state=tk.NORMAL)
        self.log_box.insert(tk.END, text + "\n")
        self.log_box.see(tk.END)
        self.log_box.configure(state=tk.DISABLED)

    def _set_running(self, running: bool) -> None:
        self.btn_sync.configure(state=tk.DISABLED if running else tk.NORMAL)
        self.btn_dry.configure(state=tk.DISABLED if running else tk.NORMAL)
        self.btn_stop.configure(state=tk.NORMAL if running else tk.DISABLED)

    def _stop(self) -> None:
        self.stop_event.set()
        self.status_var.set("Stopping after current request...")

    def _start(self, *, dry_run: bool) -> None:
        edit_str = self.edit_var.get().strip()
        if not edit_str or not Path(edit_str).exists():
            messagebox.showerror("Missing EDIT", "Please select a valid EDIT00000000 file.")
            return
        try:
            season = int(self.season_var.get().strip())
            max_m = int(self.matches_var.get().strip())
        except ValueError:
            messagebox.showerror("Invalid Input", "Season year and Matches/team must be integers.")
            return

        self.stop_event.clear()
        self.prog["value"] = 0
        self.log_box.configure(state=tk.NORMAL)
        self.log_box.delete("1.0", tk.END)
        self.log_box.configure(state=tk.DISABLED)
        self._set_running(True)
        self.status_var.set("Starting...")

        out_str = self.out_var.get().strip()
        key_str = self.key_var.get().strip()
        export_dir = (app_dir() / "out" / "fhe_db") if self.export_fhe_var.get() else None

        def work() -> None:
            try:
                res = run_sync(
                    edit_path=Path(edit_str),
                    season=season,
                    leagues_spec=self.leagues_var.get().strip() or "top5",
                    since=self.since_var.get().strip() or None,
                    until=self.until_var.get().strip() or None,
                    max_matches=max_m,
                    teams_filter=self.teams_var.get().strip() or None,
                    key_path=Path(key_str) if key_str else None,
                    out_edit=Path(out_str) if (out_str and not dry_run) else None,
                    export_fhe_db=export_dir,
                    dry_run=dry_run,
                    log_fn=lambda msg: self.log_q.put(("log", msg)),
                    progress_fn=lambda i, n, nm: self.log_q.put(("prog", (i, n, nm))),
                    stop_event=self.stop_event,
                )
                self.log_q.put(("done", res))
            except Exception as ex:
                self.log_q.put(("err", str(ex)))

        self.worker = threading.Thread(target=work, daemon=True)
        self.worker.start()

    def _drain_queue(self) -> None:
        try:
            while True:
                kind, payload = self.log_q.get_nowait()
                if kind == "log":
                    self._append_log(payload)
                elif kind == "prog":
                    i, n, nm = payload
                    self.prog["maximum"] = max(n, 1)
                    self.prog["value"] = i
                    self.status_var.set(f"[{i}/{n}] {nm}")
                elif kind == "done":
                    self._set_running(False)
                    if payload.get("cancelled"):
                        self.status_var.set(f"Stopped — {payload['updated']} teams updated before cancel.")
                    else:
                        msg = f"Done! Updated {payload['updated']} teams ({payload['unmatched']} unmatched)."
                        self.status_var.set(msg)
                        if payload.get("saved_edit"):
                            messagebox.showinfo("Sync Complete", f"{msg}\n\nSaved & verified:\n{payload['saved_edit']}")
                elif kind == "err":
                    self._set_running(False)
                    self.status_var.set("Error — see log.")
                    self._append_log(f"[ERROR] {payload}")
                    messagebox.showerror("Sync Failed", payload)
        except queue.Empty:
            pass
        self.root.after(100, self._drain_queue)


def launch_gui(initial_edit: Optional[str] = None) -> None:
    root = tk.Tk()
    TacticsSyncGUI(root, initial_edit=initial_edit)
    root.mainloop()
