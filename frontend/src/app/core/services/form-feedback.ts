import { DOCUMENT } from '@angular/common';
import { Injectable, inject } from '@angular/core';

/** Feedback accesible para formularios HTML, reactivos y ngForm existentes. */
@Injectable({providedIn:'root'})
export class FormFeedback {
 private doc=inject(DOCUMENT);private sequence=0;
 constructor(){
  this.doc.addEventListener('invalid',e=>this.check(e.target as HTMLElement,true),true);
  this.doc.addEventListener('blur',e=>this.check(e.target as HTMLElement,true),true);
  this.doc.addEventListener('input',e=>this.check(e.target as HTMLElement,false),true);
  this.doc.addEventListener('change',e=>this.check(e.target as HTMLElement,false),true);
  this.doc.addEventListener('submit',e=>{
   const form=e.target;if(!(form instanceof HTMLFormElement))return;
   let first:HTMLElement|undefined;
   for(const node of Array.from(form.querySelectorAll('input,select,textarea'))){if(!this.check(node as HTMLElement,true))first??=node as HTMLElement;}
   if(first){e.preventDefault();e.stopImmediatePropagation();first.focus();}
  },true);
 }
 private check(node:HTMLElement,show:boolean):boolean {
  if(!(node instanceof HTMLInputElement || node instanceof HTMLSelectElement || node instanceof HTMLTextAreaElement)||node.disabled||!node.willValidate)return true;
  const currentId=node.dataset['feedbackId'];const current=currentId?this.doc.getElementById(currentId):null;
  // Solo normalizamos vacío requerido. No sobrescribimos otras reglas personalizadas.
  if(node.dataset['blankValidity']){node.setCustomValidity('');delete node.dataset['blankValidity'];}
  if(node.required&&typeof node.value==='string'&&!node.value.trim()&&!(node instanceof HTMLInputElement&&['checkbox','radio'].includes(node.type))){node.setCustomValidity('Este campo es obligatorio; no puede quedar vacío.');node.dataset['blankValidity']='1';}
  const v=node.validity;
  let message='';
  if(!v.valid){message=v.valueMissing||node.dataset['blankValidity']?'Este campo es obligatorio; no puede quedar vacío.':v.typeMismatch?'Ingresa un valor válido para este campo.':v.rangeUnderflow?`El valor mínimo es ${node.getAttribute('min')}.`:v.rangeOverflow?`El valor máximo es ${node.getAttribute('max')}.`:v.tooShort?`Ingresa al menos ${node.getAttribute('minlength')} caracteres.`:v.stepMismatch?'Revisa los decimales o el incremento permitido.':v.badInput?'Ingresa un número válido.':v.patternMismatch?'El formato no es válido.':node.validationMessage||'Revisa este campo.';}
  // minlength de ngModel no siempre aparece en validity al escribir por código.
  const min=Number(node.getAttribute('minlength'));if(!message&&min>0&&node.value.trim().length>0&&node.value.trim().length<min)message=`Ingresa al menos ${min} caracteres.`;
  if(!message){current?.remove();node.removeAttribute('aria-invalid');if(currentId){const ids=(node.getAttribute('aria-describedby')||'').split(' ').filter(id=>id!==currentId);if(ids.length)node.setAttribute('aria-describedby',ids.join(' '));else node.removeAttribute('aria-describedby');}return true;}
  if(show||current){const span=current||this.doc.createElement('span');if(!current){
   const label=node.closest('label');const name=label?Array.from(label.childNodes).filter(n=>n.nodeType===3).map(n=>n.textContent?.trim()).filter(Boolean).join(' '):'';
   if(name&&!node.hasAttribute('aria-label'))node.setAttribute('aria-label',name);
   span.id=currentId||`field-feedback-${++this.sequence}`;node.dataset['feedbackId']=span.id;span.className='field-feedback';span.setAttribute('role','alert');node.insertAdjacentElement('afterend',span);const ids=new Set((node.getAttribute('aria-describedby')||'').split(' ').filter(Boolean));ids.add(span.id);node.setAttribute('aria-describedby',[...ids].join(' '));}span.textContent=message;node.setAttribute('aria-invalid','true');}
  return false;
 }
}
