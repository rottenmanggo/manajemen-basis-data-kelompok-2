import kagglehub
from pathlib import Path

path = kagglehub.dataset_download("yogisyahroni/data-logistic-indonesia")
print("Lokasi dataset:", path)

print("\nIsi folder:")
for f in sorted(Path(path).rglob("*")):
    if f.is_file():
        size_mb = f.stat().st_size / (1024 * 1024)
        print(f"{f.name:40s} {size_mb:10.1f} MB")