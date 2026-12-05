import { Component, signal, inject } from '@angular/core';
import { FormFeedback } from './core/services/form-feedback';
import { RouterOutlet } from '@angular/router';

@Component({
  imports: [RouterOutlet],
  selector: 'app-root',
  styleUrl: './app.css',
  templateUrl: './app.html',
})
export class App {
  private feedback = inject(FormFeedback);
  protected readonly title = signal('SI2-Frontend');
}
