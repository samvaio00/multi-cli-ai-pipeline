export type Pipeline = {
  id: number;
  name: string;
  description: string;
  project_path: string;
  enabled_steps: string[];
  created_at: string;
  updated_at: string;
};

export type Job = {
  id: number;
  pipeline_id: number;
  task_text: string;
  status: string;
  current_step: string;
  created_at: string;
  started_at: string | null;
  finished_at: string | null;
  error_message: string;
  run_dir: string;
};

export type StepRun = {
  id: number;
  job_id: number;
  step_name: string;
  order_index: number;
  status: string;
  started_at: string | null;
  finished_at: string | null;
  command: string;
  input_file: string;
  output_file: string;
  stdout_file: string;
  stderr_file: string;
  exit_code: number | null;
  error_message: string;
};
