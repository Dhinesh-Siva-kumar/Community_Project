import {
  Component, ElementRef, EventEmitter, Input, OnChanges, OnDestroy, Output,
  SimpleChanges, ViewChild, computed, signal,
} from '@angular/core';
import { CommonModule } from '@angular/common';
import { TranslatePipe } from '@ngx-translate/core';
import { ScrollLockDirective } from '../../directives/scroll-lock.directive';

const MAX_FRAME = 260;
const MIN_FRAME = 160;
// Modal's own side margin (calc(100vw - 32px)) + .acm-body's left+right padding (24px each) —
// kept in sync with avatar-crop-modal.component.scss so the frame never overflows the modal
// on narrow phones (260px doesn't fit inside a 320px-wide screen once that's subtracted).
const FRAME_SIDE_MARGIN = 80;
const OUTPUT_SIZE = 512;
const MIN_ZOOM = 1;
const MAX_ZOOM = 3;

/**
 * Pick-a-photo flow's crop/center/preview step. Pans and zooms the source image
 * behind a fixed circular frame — the same shape the avatar renders in
 * everywhere else — and exports exactly what's inside that frame as a square
 * JPEG blob. Plain drag/zoom math over a <canvas>, no cropper dependency.
 */
@Component({
  selector: 'app-avatar-crop-modal',
  standalone: true,
  imports: [CommonModule, TranslatePipe, ScrollLockDirective],
  templateUrl: './avatar-crop-modal.component.html',
  styleUrls: ['./avatar-crop-modal.component.scss'],
})
export class AvatarCropModalComponent implements OnChanges, OnDestroy {
  @Input() file: File | null = null;
  @Output() cropped = new EventEmitter<Blob>();
  @Output() cancelled = new EventEmitter<void>();

  @ViewChild('imgEl') private imgRef?: ElementRef<HTMLImageElement>;
  @ViewChild('previewCanvas') private previewCanvasRef?: ElementRef<HTMLCanvasElement>;

  /** Recomputed each time the modal opens, so it always fits the current viewport. */
  frame = signal(MAX_FRAME);

  imageUrl = signal<string | null>(null);
  imageReady = signal(false);
  saving = signal(false);

  private naturalWidth = signal(0);
  private naturalHeight = signal(0);
  private coverWidth = signal(0);
  private coverHeight = signal(0);

  zoom = signal(MIN_ZOOM);
  offsetX = signal(0);
  offsetY = signal(0);

  displayWidth = computed(() => this.coverWidth() * this.zoom());
  displayHeight = computed(() => this.coverHeight() * this.zoom());

  private dragging = false;
  private dragStartX = 0;
  private dragStartY = 0;
  private dragOriginX = 0;
  private dragOriginY = 0;
  private objectUrl: string | null = null;

  ngOnChanges(changes: SimpleChanges): void {
    if (!('file' in changes)) return;
    this.revokeObjectUrl();
    this.imageReady.set(false);
    this.zoom.set(MIN_ZOOM);
    this.offsetX.set(0);
    this.offsetY.set(0);
    if (this.file) {
      this.frame.set(this.computeFrameSize());
      this.objectUrl = URL.createObjectURL(this.file);
      this.imageUrl.set(this.objectUrl);
    } else {
      this.imageUrl.set(null);
    }
  }

  private computeFrameSize(): number {
    if (typeof window === 'undefined') return MAX_FRAME;
    return this.clampNum(window.innerWidth - FRAME_SIDE_MARGIN, MIN_FRAME, MAX_FRAME);
  }

  ngOnDestroy(): void {
    this.revokeObjectUrl();
  }

  private revokeObjectUrl(): void {
    if (this.objectUrl) { URL.revokeObjectURL(this.objectUrl); this.objectUrl = null; }
  }

  onImageLoad(): void {
    const img = this.imgRef?.nativeElement;
    if (!img) return;
    const nw = img.naturalWidth || 1;
    const nh = img.naturalHeight || 1;
    this.naturalWidth.set(nw);
    this.naturalHeight.set(nh);
    const frame = this.frame();
    const scaleBase = Math.max(frame / nw, frame / nh);
    this.coverWidth.set(nw * scaleBase);
    this.coverHeight.set(nh * scaleBase);
    this.zoom.set(MIN_ZOOM);
    this.offsetX.set(0);
    this.offsetY.set(0);
    this.imageReady.set(true);
    this.updatePreview();
  }

  onZoomInput(event: Event): void {
    const value = Number((event.target as HTMLInputElement).value);
    this.zoom.set(this.clampNum(value, MIN_ZOOM, MAX_ZOOM));
    this.clampOffsets();
    this.updatePreview();
  }

  centerImage(): void {
    this.offsetX.set(0);
    this.offsetY.set(0);
    this.updatePreview();
  }

  onPointerDown(event: PointerEvent): void {
    if (!this.imageReady()) return;
    this.dragging = true;
    this.dragStartX = event.clientX;
    this.dragStartY = event.clientY;
    this.dragOriginX = this.offsetX();
    this.dragOriginY = this.offsetY();
    (event.currentTarget as HTMLElement).setPointerCapture?.(event.pointerId);
    event.preventDefault();
  }

  onPointerMove(event: PointerEvent): void {
    if (!this.dragging) return;
    this.offsetX.set(this.dragOriginX + (event.clientX - this.dragStartX));
    this.offsetY.set(this.dragOriginY + (event.clientY - this.dragStartY));
    this.clampOffsets();
    this.updatePreview();
  }

  onPointerUp(): void {
    this.dragging = false;
  }

  private clampNum(v: number, min: number, max: number): number {
    return Math.min(max, Math.max(min, v));
  }

  private clampOffsets(): void {
    const frame = this.frame();
    const maxX = Math.max(0, (this.displayWidth() - frame) / 2);
    const maxY = Math.max(0, (this.displayHeight() - frame) / 2);
    this.offsetX.set(this.clampNum(this.offsetX(), -maxX, maxX));
    this.offsetY.set(this.clampNum(this.offsetY(), -maxY, maxY));
  }

  /** Natural-image-space source square for the frame as currently panned/zoomed. */
  private sourceRect(): { sx: number; sy: number; s: number } {
    const frame = this.frame();
    const scale = this.displayWidth() / this.naturalWidth();
    const s = frame / scale;
    const sx = this.clampNum((this.displayWidth() / 2 - frame / 2 - this.offsetX()) / scale, 0, Math.max(0, this.naturalWidth() - s));
    const sy = this.clampNum((this.displayHeight() / 2 - frame / 2 - this.offsetY()) / scale, 0, Math.max(0, this.naturalHeight() - s));
    return { sx, sy, s };
  }

  private updatePreview(): void {
    const img = this.imgRef?.nativeElement;
    const canvas = this.previewCanvasRef?.nativeElement;
    if (!img || !canvas || !this.imageReady()) return;
    const ctx = canvas.getContext('2d');
    if (!ctx) return;
    const { sx, sy, s } = this.sourceRect();
    ctx.clearRect(0, 0, canvas.width, canvas.height);
    ctx.drawImage(img, sx, sy, s, s, 0, 0, canvas.width, canvas.height);
  }

  cancel(): void {
    if (this.saving()) return;
    this.cancelled.emit();
  }

  confirm(): void {
    const img = this.imgRef?.nativeElement;
    if (!img || !this.imageReady() || this.saving()) return;
    this.saving.set(true);
    const canvas = document.createElement('canvas');
    canvas.width = OUTPUT_SIZE;
    canvas.height = OUTPUT_SIZE;
    const ctx = canvas.getContext('2d');
    if (!ctx) { this.saving.set(false); return; }
    const { sx, sy, s } = this.sourceRect();
    ctx.drawImage(img, sx, sy, s, s, 0, 0, OUTPUT_SIZE, OUTPUT_SIZE);
    canvas.toBlob((blob) => {
      this.saving.set(false);
      if (blob) this.cropped.emit(blob);
    }, 'image/jpeg', 0.92);
  }
}
