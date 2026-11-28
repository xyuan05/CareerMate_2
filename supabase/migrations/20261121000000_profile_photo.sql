-- Profile photo (added after the report's data dictionary, Table 4.3 USER_PROFILE).
-- photo_path is the Storage object path of the user's current photo ('' = none).
alter table public.user_profiles
  add column if not exists photo_path text not null default '';

-- Private bucket for profile photos (no policies => backend only, like resumes).
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('profile-photos', 'profile-photos', false, 2097152,
        array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do nothing;
