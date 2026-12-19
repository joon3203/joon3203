from huggingface_hub import snapshot_download,constants,HfApi
from pathlib import Path
import shutil,sys
from jupiter import MODEL
root=Path(constants.HF_HUB_CACHE)
root.mkdir(parents=True,exist_ok=True)
print('공개 저장소와 남은 공간 확인 중…')
info=HfApi().model_info(MODEL,files_metadata=True)
total=sum(x.size or 0 for x in info.siblings)
if total<12_000_000_000:sys.exit('모델 파일 정보를 확인하지 못했습니다. 기존 모델 유지.')
cache=root/('models--'+MODEL.replace('/','--'))/'blobs'
saved=sum(x.stat().st_size for x in cache.glob('*') if x.is_file() and not x.is_symlink())
need=max(0,total-saved)+5_000_000_000
if shutil.disk_usage(root).free<need:sys.exit(f'여유 공간이 부족합니다. 약 {need/1e9:.1f}GB 확보 후 다시 실행하세요.')
print(f'{MODEL} · {total/1e9:.1f} GB · 중단되면 다시 실행하세요.')
path=snapshot_download(MODEL,revision=info.sha,max_workers=3)
(Path(sys.prefix)/'snapshot').write_text(str(path))
