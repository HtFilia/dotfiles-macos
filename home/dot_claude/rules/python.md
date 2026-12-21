---
paths:
  - "**/*.py"
  - "**/pyproject.toml"
---

# Python

- uv for everything: `uv run`, `uv add`, `uv add --dev`, `uv venv`. Never
  `pip install` anywhere. There is no system Python to use: uv provides the
  interpreter of each project, which pins its own version (`requires-python`,
  `.python-version`).
- Annotate every function signature and public API; let local variables be
  inferred. Type-check with Pyrefly (`uv add --dev pyrefly`,
  `uv run pyrefly check`, configured under `[tool.pyrefly]`), not mypy or
  basedpyright. Neovim runs Pyrefly, and its result is the one that counts.
- Data: Polars for new projects, with lazy queries, strict dtypes and every
  core (`sysctl -n hw.ncpu` counts them; do not hardcode the number). Convert with `.to_pandas()` only at the edge where a library
  requires pandas.
- No Jupyter notebooks: write modules and scripts run with `uv run`.
- Fake data: `numpy.random.default_rng(seed)` for series and prices, Faker
  for names and text, with the seed as a parameter.
- PyTorch: the default PyPI wheels through uv (Apple Silicon has no CUDA);
  the GPU is reached through MPS (`torch.device("mps")`).
- Tests, once the POC is validated: pytest, Hypothesis for properties,
  pytest-benchmark for hot paths.
