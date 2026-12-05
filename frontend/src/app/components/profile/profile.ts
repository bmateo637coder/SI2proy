import { RequiredField } from '../../core/directives/required-field';
import { Component, ChangeDetectorRef } from '@angular/core';
import { FormBuilder, FormGroup, Validators, ReactiveFormsModule } from '@angular/forms';
import { HttpClient, HttpHeaders } from '@angular/common/http';
import { CommonModule } from '@angular/common';
import { environment } from '../../../environments/environment';

@Component({
  standalone: true,
  imports: [RequiredField,ReactiveFormsModule, CommonModule],
  selector: 'app-profile',
  styleUrl: './profile.css',
  templateUrl: './profile.html',
})
export class Profile {
  passwordForm: FormGroup;
  mensaje: string = '';
  error: boolean = false;

  constructor(private fb: FormBuilder, private http: HttpClient, private cdr: ChangeDetectorRef) {
    this.passwordForm = this.fb.group({
      nueva_password: ['', [
        Validators.required, 
        Validators.minLength(8),
        Validators.pattern(/^(?=.*[A-Z])(?=.*\d)(?=.*[@$!%*?&])[A-Za-z\d@$!%*?&]+$/)
      ]]
    });
  }

  cambiarPassword() {
    if (this.passwordForm.valid) {
      const token = localStorage.getItem('token');
      const headers = new HttpHeaders().set('Authorization', `Bearer ${token}`);
      
      this.http.put(`${environment.apiUrl}/users/me/password`, this.passwordForm.value, { headers }).subscribe({
        next: (res: any) => {
          this.mensaje = '¡Contraseña actualizada con éxito!';
          this.error = false;
          this.passwordForm.reset();
          this.cdr.detectChanges();
        },
        error: (err) => {
          this.mensaje = 'Error al actualizar la contraseña.';
          this.error = true;
          this.cdr.detectChanges();
        }
      });
    } else {
      this.passwordForm.markAllAsTouched();
    }
  }
}
