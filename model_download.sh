#!/bin/bash
# Use the active Python environment and the same defaults as activate_ml.
set -euo pipefail

export HF_XET_HIGH_PERFORMANCE="${HF_XET_HIGH_PERFORMANCE:-1}"
export HF_HUB_DISABLE_SHARED_BLOBS="${HF_HUB_DISABLE_SHARED_BLOBS:-0}"

if [[ -z "${HF_HOME:-}" ]]; then
    if [[ -n "${HF_HUB_CACHE:-}" ]]; then
        HF_HOME="$(dirname -- "$HF_HUB_CACHE")"
    else
        workspace_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
        HF_HOME="$workspace_dir/models/huggingface"
    fi
    export HF_HOME
fi

# Read the program from fd 3 so stdin stays available for interactive prompts.
exec python3 /dev/fd/3 "$@" 3<<'PY'
"""Download a Hugging Face snapshot and optionally prepare it for seeding."""

import argparse
import os
from pathlib import Path
import re
import sys
import tempfile


def parse_args():
    parser = argparse.ArgumentParser(
        prog="./model_download.sh",
        description="Download a full Hugging Face repository. Rerun to finish a partial download.",
        epilog="Example: ./model_download.sh Qwen/Qwen3.8-27B --seed",
        allow_abbrev=False,
    )
    parser.add_argument("repo", nargs="?", help="Repository ID, e.g. Qwen/Qwen3.8-27B")
    parser.add_argument("-m", "--model", help="Alternative to the positional repository ID")
    parser.add_argument("-r", "--repo-type", choices=("auto", "model", "dataset", "space"),
                        type=str.lower, default=os.getenv("REPO_TYPE") or "auto", help="Detect by default")
    parser.add_argument("--dataset", dest="repo_type", action="store_const", const="dataset",
                        help="Shortcut for --repo-type dataset")
    parser.add_argument("-p", "--path", type=Path, help="Override HF_HOME (cache in PATH/hub)")
    parser.add_argument("-q", "--quantization", type=str.upper, choices=("GGUF", "GPTQ"),
                        help="Append a quantization suffix to the model ID")
    parser.add_argument("-y", "--yes", "--auto", action="store_true", help="Accept snapshot updates")
    parser.add_argument("--update-and-prune", action="store_true",
                        help="On update, check the new files and remove all other cached revisions "
                             "of this repo. Keeps seed directories. Skips cleanup if already current.")
    parser.add_argument("--seed", action="store_true",
                        help="Hard-link this revision under HF_HOME/../torrents on the same filesystem. "
                             "Use read-only access. No torrent client is started.")
    args = parser.parse_args()
    if args.repo and args.model:
        parser.error("Specify only one repository")
    args.repo = args.repo or args.model
    if not args.repo and not (args.yes or args.update_and_prune):
        args.repo = input("Hugging Face repository (ORG/NAME): ").strip()
    if not args.repo:
        parser.error("Please supply a repository ID")
    if args.quantization:
        if args.repo_type not in ("model", "auto"):
            parser.error("Quantization suffixes apply only to models")
        args.repo_type = "model"
        if f"-{args.quantization}" not in args.repo.upper():
            args.repo += f"-{args.quantization}"
    return args


def prepare_seed(snapshot, files, root):
    # Link only the files listed by the Hub, following both repo-local and shared blobs.
    repo = snapshot.parent.parent
    target = root / f"{repo.name}--{snapshot.name}"
    root.mkdir(parents=True, exist_ok=True)
    if target.is_symlink():
        raise RuntimeError(f"Refusing to follow seed directory symlink: {target}")
    if target.exists():
        existing = {p.relative_to(target) for p in target.rglob("*") if p.is_symlink() or not p.is_dir()}
        if existing != files.keys() or any(
            (target / name).is_symlink() or not (target / name).samefile(snapshot / name)
            for name in files
        ):
            raise RuntimeError(f"Existing seed differs from the snapshot. Left unchanged: {target}")
    else:
        # Publish only a complete directory. A failed link never falls back to a full copy.
        allowed = (snapshot, repo / "blobs", repo.parent / "blobs")
        with tempfile.TemporaryDirectory(dir=root) as tmp:
            stage = Path(tmp) / "files"
            for name in files:
                source = (snapshot / name).resolve(strict=True)
                if not any(source.is_relative_to(base) for base in allowed):
                    raise RuntimeError(f"Unexpected link outside the model cache: {name}")
                dest = stage / name
                dest.parent.mkdir(parents=True, exist_ok=True)
                try:
                    os.link(source, dest)
                except OSError as exc:
                    raise RuntimeError(
                        f"Cannot hard-link {name}. The cache and seed directory must support "
                        f"hard links on the same filesystem. {exc}"
                    ) from exc
            stage.rename(target)
    print(f"Seed directory: {target}")
    print("Use read-only access. Editing these files also changes the cached weights.")


def check_files(hf, snapshot, files, request):
    for name, size in files.items():
        path = snapshot / name
        if not path.is_file() or path.stat().st_size != size:
            print(f"Retrying missing or wrong-sized file: {name}", file=sys.stderr)
            hf.hf_hub_download(**request, filename=str(name), force_download=True)
            if not path.is_file() or path.stat().st_size != size:
                raise RuntimeError(f"File still missing or wrong size after retry: {name}")
    print(f"Checked {len(files)} file sizes in {snapshot}")


def prune(hf, repo, old):
    plan = hf.scan_cache_dir(repo.parent).delete_revisions(*(path.name for path in old))
    if plan.repos or plan.snapshots != old:
        raise RuntimeError("Cache changed or contains ambiguous revisions. Skipping cleanup.")
    plan.execute()
    for path in old:
        if path.exists():
            raise RuntimeError(f"Could not remove {path}")
        (repo / "trees" / f"{path.name}.json").unlink(missing_ok=True)
    print(f"Removed {len(old)} previous snapshot(s) from {repo.name}")


def download(args):
    # The Hub reads paths at import time. An explicit --path overrides both variables.
    if args.path:
        home = args.path.expanduser().absolute()
        os.environ["HF_HOME"] = str(home)
        os.environ["HF_HUB_CACHE"] = str(home / "hub")

    try:
        import huggingface_hub as hf
        from huggingface_hub.constants import HF_HOME, HF_HUB_CACHE
        from huggingface_hub.errors import GatedRepoError, RepositoryNotFoundError
    except ImportError:
        sys.exit("Activate an environment from installers/05_setup_env.sh with huggingface_hub installed.")

    cache = Path(HF_HUB_CACHE).resolve()
    kinds = ("model", "dataset", "space") if args.repo_type == "auto" else (args.repo_type,)
    api = hf.HfApi()
    for kind in kinds:
        try:
            info = api.repo_info(args.repo, repo_type=kind, files_metadata=True)
            break
        except GatedRepoError:
            raise
        except RepositoryNotFoundError:
            if kind == kinds[-1]:
                raise

    # Pin the check, transfer and any repairs to the same commit, even if main moves.
    if not re.fullmatch(r"[0-9a-f]{40}|[0-9a-f]{64}", info.sha or ""):
        raise RuntimeError("Hub returned an invalid revision")
    files = {Path(item.rfilename): item.size for item in info.siblings or []}
    if not files or any(p.is_absolute() or ".." in p.parts or size is None for p, size in files.items()):
        raise RuntimeError("Missing or invalid file metadata. Cannot verify the snapshot.")

    repo = cache / f"{kind}s--{args.repo.replace('/', '--')}"
    ref = repo / "refs/main"
    previous = ref.read_text().strip() if ref.is_file() else None
    old = {p for p in (repo / "snapshots").glob("*") if p.is_dir() and p.name != info.sha}
    updating = bool(old) and previous != info.sha
    if updating and not (args.yes or args.update_and_prune):
        if input(f"Download new revision {info.sha} of {args.repo}? [y/N] ").lower() not in ("y", "yes"):
            print("Keeping the cached revision.")
            return

    request = dict(repo_id=args.repo, repo_type=kind, revision=info.sha, cache_dir=cache)
    # hf download uses this same function for whole repositories, with its native worker defaults.
    snapshot = Path(hf.snapshot_download(**request))
    check_files(hf, snapshot, files, request)

    # A commit-pinned download does not advance refs/main. Publish it only after verification.
    if previous != info.sha:
        ref.parent.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(dir=ref.parent) as tmp:
            new_ref = Path(tmp) / "main"
            new_ref.write_text(info.sha)
            new_ref.replace(ref)

    if args.seed:
        prepare_seed(snapshot, files, Path(HF_HOME).resolve().parent / "torrents")
    if args.update_and_prune:
        if updating:
            prune(hf, repo, old)
        else:
            print("No revision change to prune.")


if __name__ == "__main__":
    try:
        download(parse_args())
    except KeyboardInterrupt:
        sys.exit(130)
    except EOFError:
        sys.exit("Missing input. Supply a repository ID and use -y to accept updates.")
    except Exception as exc:
        sys.exit(f"Download failed: {exc}")
PY
