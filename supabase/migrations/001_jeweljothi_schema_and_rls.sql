-- ============================================================================
-- JewelJothi Technologies — Internal CRM Supabase (Postgres) Migration & RLS
-- Tables: roles, users, companies, company_packages, package_items, leads,
--         projects, project_items, tasks, comments, attachments,
--         notifications, activity_log, daily_posts
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

CREATE TABLE IF NOT EXISTS roles (
  id BIGSERIAL PRIMARY KEY,
  name TEXT UNIQUE NOT NULL,
  slug TEXT UNIQUE NOT NULL,
  description TEXT DEFAULT '',
  active BOOLEAN DEFAULT TRUE,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS users (
  id BIGSERIAL PRIMARY KEY,
  country_code TEXT NOT NULL DEFAULT '+91',
  mobile TEXT UNIQUE NOT NULL,
  name TEXT NOT NULL,
  initials TEXT NOT NULL,
  role_id BIGINT NOT NULL REFERENCES roles(id),
  photo_url TEXT DEFAULT '',
  active BOOLEAN DEFAULT TRUE,
  is_sample BOOLEAN DEFAULT FALSE,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS companies (
  id BIGSERIAL PRIMARY KEY,
  code TEXT NOT NULL,
  name TEXT NOT NULL,
  logo_url TEXT DEFAULT '',
  category TEXT NOT NULL,
  contact_person TEXT DEFAULT '',
  phone TEXT DEFAULT '',
  email TEXT DEFAULT '',
  location TEXT DEFAULT 'Coimbatore',
  status TEXT NOT NULL DEFAULT 'Active', -- Lead | Active | Paused | Completed
  video_editor_id BIGINT REFERENCES users(id),
  script_writer_id BIGINT REFERENCES users(id),
  web_developer_id BIGINT REFERENCES users(id),
  digital_marketer_id BIGINT REFERENCES users(id),
  video_generator_id BIGINT REFERENCES users(id),
  crh_id BIGINT REFERENCES users(id), -- Client Relationship Handler
  notes TEXT DEFAULT '',
  credentials_encrypted TEXT DEFAULT '',
  waiting_on_client TEXT DEFAULT '',
  is_sample BOOLEAN DEFAULT FALSE,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS company_packages (
  id BIGSERIAL PRIMARY KEY,
  company_id BIGINT NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
  package_name TEXT NOT NULL,
  start_date DATE NOT NULL,
  end_date DATE NOT NULL,
  month_key TEXT NOT NULL,
  active BOOLEAN DEFAULT TRUE,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS package_items (
  id BIGSERIAL PRIMARY KEY,
  package_id BIGINT NOT NULL REFERENCES company_packages(id) ON DELETE CASCADE,
  company_id BIGINT NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
  item_type TEXT NOT NULL, -- reels | videos | posters | posts | website_pages | seo_tasks | ads | other
  label TEXT NOT NULL,
  target_count INTEGER NOT NULL DEFAULT 0,
  completed_count INTEGER NOT NULL DEFAULT 0,
  in_progress_count INTEGER NOT NULL DEFAULT 0,
  approval_status TEXT DEFAULT 'Pending', -- Pending | Approved | Revision
  revision_count INTEGER DEFAULT 0
);

CREATE TABLE IF NOT EXISTS leads (
  id BIGSERIAL PRIMARY KEY,
  business_name TEXT NOT NULL,
  category TEXT NOT NULL,
  contact_person TEXT NOT NULL,
  phone TEXT NOT NULL,
  email TEXT DEFAULT '',
  location TEXT DEFAULT 'Coimbatore',
  interested_services TEXT DEFAULT '',
  estimated_budget NUMERIC DEFAULT 0,
  stage TEXT NOT NULL DEFAULT 'Lead', -- Lead | Contacted | Meeting | Proposal | Converted
  handler_id BIGINT NOT NULL REFERENCES users(id),
  converted_company_id BIGINT REFERENCES companies(id),
  notes TEXT DEFAULT '',
  is_sample BOOLEAN DEFAULT FALSE,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS projects (
  id BIGSERIAL PRIMARY KEY,
  company_id BIGINT NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  service_type TEXT NOT NULL, -- Reels | Videos | Website | SEO | Posters | Ads | Other
  package_name TEXT DEFAULT '',
  start_date DATE NOT NULL,
  deadline DATE NOT NULL,
  assignee_ids_json JSONB DEFAULT '[]'::jsonb,
  lead_assignee_id BIGINT REFERENCES users(id),
  status TEXT NOT NULL DEFAULT 'In Progress', -- Not Started | In Progress | Waiting for Client | Review | Completed
  required_count INTEGER NOT NULL DEFAULT 1,
  delivered_count INTEGER NOT NULL DEFAULT 0,
  approval_status TEXT DEFAULT 'Pending', -- Pending | Approved | Revision
  revision_count INTEGER DEFAULT 0,
  waiting_reason TEXT DEFAULT '',
  is_sample BOOLEAN DEFAULT FALSE,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS project_items (
  id BIGSERIAL PRIMARY KEY,
  project_id BIGINT NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'In Progress', -- Pending | In Progress | Waiting Approval | Revision | Delivered
  approval_status TEXT DEFAULT 'Pending',
  revision_count INTEGER DEFAULT 0,
  proof_link TEXT DEFAULT '',
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS tasks (
  id BIGSERIAL PRIMARY KEY,
  company_id BIGINT NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
  project_id BIGINT REFERENCES projects(id) ON DELETE SET NULL,
  title TEXT NOT NULL,
  description TEXT DEFAULT '',
  quadrant TEXT NOT NULL DEFAULT 'do_now', -- do_now | schedule | delegate | later | done
  status TEXT NOT NULL DEFAULT 'In Progress', -- Not Started | In Progress | Waiting for Client | Review | Done
  service_type TEXT DEFAULT 'Digital Marketing',
  assignee_id BIGINT NOT NULL REFERENCES users(id),
  created_by_id BIGINT REFERENCES users(id),
  due_date DATE NOT NULL,
  position INTEGER DEFAULT 0,
  recurring_rule TEXT DEFAULT 'None', -- None | Daily | Weekly | Monthly
  attachment_url TEXT DEFAULT '',
  drive_link TEXT DEFAULT '',
  approval_status TEXT DEFAULT 'Pending', -- Pending | Approved | Revision
  revision_count INTEGER DEFAULT 0,
  completed_at TIMESTAMPTZ,
  is_sample BOOLEAN DEFAULT FALSE,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS comments (
  id BIGSERIAL PRIMARY KEY,
  task_id BIGINT NOT NULL REFERENCES tasks(id) ON DELETE CASCADE,
  user_id BIGINT NOT NULL REFERENCES users(id),
  body TEXT NOT NULL,
  mentions_json JSONB DEFAULT '[]'::jsonb,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS attachments (
  id BIGSERIAL PRIMARY KEY,
  company_id BIGINT REFERENCES companies(id) ON DELETE CASCADE,
  task_id BIGINT REFERENCES tasks(id) ON DELETE CASCADE,
  file_name TEXT NOT NULL,
  file_url TEXT NOT NULL,
  uploaded_by_id BIGINT REFERENCES users(id),
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS notifications (
  id BIGSERIAL PRIMARY KEY,
  user_id BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  type TEXT NOT NULL, -- assigned | due_soon | overdue | mention | system
  title TEXT NOT NULL,
  message TEXT NOT NULL,
  entity_type TEXT DEFAULT 'task',
  entity_id BIGINT DEFAULT 0,
  is_read BOOLEAN DEFAULT FALSE,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS activity_log (
  id BIGSERIAL PRIMARY KEY,
  user_id BIGINT REFERENCES users(id),
  user_name TEXT NOT NULL,
  user_role TEXT NOT NULL,
  action TEXT NOT NULL,
  entity_type TEXT NOT NULL,
  entity_id BIGINT DEFAULT 0,
  company_name TEXT DEFAULT '',
  details TEXT DEFAULT '',
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- ============================================================================
-- ROW LEVEL SECURITY (RLS) POLICIES
-- ============================================================================
ALTER TABLE users ENABLE ROW LEVEL SECURITY;
ALTER TABLE companies ENABLE ROW LEVEL SECURITY;
ALTER TABLE projects ENABLE ROW LEVEL SECURITY;
ALTER TABLE tasks ENABLE ROW LEVEL SECURITY;
ALTER TABLE activity_log ENABLE ROW LEVEL SECURITY;

-- Shared Read Visibility for Active Authenticated Users
CREATE POLICY "Active users can view companies" ON companies
  FOR SELECT USING (EXISTS (SELECT 1 FROM users u WHERE u.mobile = auth.jwt()->>'phone' AND u.active = TRUE));

CREATE POLICY "Active users can view projects" ON projects
  FOR SELECT USING (EXISTS (SELECT 1 FROM users u WHERE u.mobile = auth.jwt()->>'phone' AND u.active = TRUE));

CREATE POLICY "Active users can view tasks" ON tasks
  FOR SELECT USING (EXISTS (SELECT 1 FROM users u WHERE u.mobile = auth.jwt()->>'phone' AND u.active = TRUE));

-- Task Edit Restriction: Admin can edit all; non-Admin can only update tasks assigned to them
CREATE POLICY "Users can update own assigned tasks or Admin all" ON tasks
  FOR UPDATE USING (
    EXISTS (
      SELECT 1 FROM users u
      JOIN roles r ON r.id = u.role_id
      WHERE u.mobile = auth.jwt()->>'phone'
      AND u.active = TRUE
      AND (r.slug = 'admin' OR tasks.assignee_id = u.id)
    )
  );

-- Company & Project Delete Restriction: Admin Only
CREATE POLICY "Only Admin can delete companies" ON companies
  FOR DELETE USING (
    EXISTS (
      SELECT 1 FROM users u JOIN roles r ON r.id = u.role_id
      WHERE u.mobile = auth.jwt()->>'phone' AND u.active = TRUE AND r.slug = 'admin'
    )
  );

CREATE POLICY "Only Admin can delete projects" ON projects
  FOR DELETE USING (
    EXISTS (
      SELECT 1 FROM users u JOIN roles r ON r.id = u.role_id
      WHERE u.mobile = auth.jwt()->>'phone' AND u.active = TRUE AND r.slug = 'admin'
    )
  );

-- Enable Supabase Realtime on operational tables
ALTER PUBLICATION supabase_realtime ADD TABLE tasks, projects, companies, leads, notifications, activity_log;

