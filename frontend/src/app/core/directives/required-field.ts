import { AfterViewInit, Directive, ElementRef, OnDestroy, inject } from '@angular/core';
import { NgControl, Validators } from '@angular/forms';
import { Subscription } from 'rxjs';

/** Expone las reglas reactivas al feedback accesible y a la validación HTML. */
@Directive({selector:'[formControlName],[formControl]',standalone:true})
export class RequiredField implements AfterViewInit,OnDestroy {
 private field=inject<ElementRef<HTMLInputElement|HTMLSelectElement|HTMLTextAreaElement>>(ElementRef).nativeElement;
 private control=inject(NgControl,{self:true,optional:true});private changes?:Subscription;private original=false;
 ngAfterViewInit(){this.original=this.field.hasAttribute('required');this.mirror();this.changes=this.control?.statusChanges?.subscribe(()=>this.mirror());}
 private mirror(){const required=this.original||!!this.control?.control?.hasValidator(Validators.required);this.field.required=required;if(required)this.field.setAttribute('aria-required','true');else this.field.removeAttribute('aria-required');}
 ngOnDestroy(){this.changes?.unsubscribe();}
}
