function mat = acpc (this)
	if ~hasVolumes(this)
		mat = eye(4);
		return;
	end
	M = map(this, 'Structures', isVolume(this.space.structure), 'Collapse', true);
	mat = affine(M(1), regtype="rigid");
end