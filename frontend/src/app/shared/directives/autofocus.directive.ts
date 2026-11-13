import { AfterViewInit, Directive, ElementRef, inject } from '@angular/core';

/** Focuses (and selects) its input when it is rendered, e.g. an inline editor. */
@Directive({ selector: '[appAutofocus]', standalone: true })
export class AutofocusDirective implements AfterViewInit {
  private el = inject<ElementRef<HTMLInputElement>>(ElementRef);

  ngAfterViewInit(): void {
    const input = this.el.nativeElement;
    input.focus();
    // ngModel writes the initial value asynchronously, so select after it lands.
    setTimeout(() => input.select?.());
  }
}
